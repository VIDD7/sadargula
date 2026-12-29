"""
Skrip pengunduh sampel foto label minuman kemasan Indonesia dari Open Food Facts
(data terbuka ODbL / CC-BY-SA) ke `ml_training/raw_samples/sekunder_internet/`.

Keunggulan ilmiah skrip ini:
1. Memakai Search API resmi `search.openfoodfacts.org/search` (stabil & cepat).
2. Memfilter produk minuman Indonesia dengan prefix barcode GS1 Indonesia (`899`)
   agar label yang terunduh benar-benar format BPOM ("Informasi Nilai Gizi" & "Komposisi").
3. Mengunduh foto asli dari kamera HP pengguna (`{imgid}.jpg`, belum terpotong ketat)
   sehingga cocok untuk melatih deteksi objek YOLO11n di kondisi nyata.
4. Mencatat sumber lengkap setiap foto di `sources_metadata.csv` untuk sitasi laporan.

Cara menjalankan (dari root proyek `C:\\Dev\\sadargula`):
    .\\backend_api\\venv\\Scripts\\python.exe ml_training\\fetch_openfoodfacts_samples.py
"""

import csv
from pathlib import Path
import re
import time
from typing import Any, Dict, List, Optional, Set, Tuple
import httpx

SEARCH_API_URL = "https://search.openfoodfacts.org/search"
IMAGES_BASE_URL = "https://images.openfoodfacts.org/images/products"
USER_AGENT = "SadarGulaResearch/1.0 (https://github.com/VIDD7/sadargula)"

TARGET_IMAGES = 80
PAGE_SIZE = 50
MAX_PAGES = 5
MIN_IMAGE_BYTES = 20_000  # Tolak gambar terlalu kecil/buram (< 20 KB)

BASE_DIR = Path(__file__).resolve().parent
OUTPUT_DIR = BASE_DIR / "raw_samples" / "sekunder_internet"
METADATA_CSV = OUTPUT_DIR / "sources_metadata.csv"


def _slugify(text: str, max_len: int = 32) -> str:
    cleaned = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return cleaned[:max_len] or "minuman"


def _barcode_to_path(code: str) -> str:
    """Mengubah barcode 13 digit (mis. 8991999112763) menjadi 899/199/911/2763."""
    if len(code) <= 8:
        return code
    padded = code.zfill(13)
    return f"{padded[0:3]}/{padded[3:6]}/{padded[6:9]}/{padded[9:]}"


def _upgrade_to_full_url(url: str) -> str:
    return re.sub(r"\.\d+\.(jpg|jpeg|png)$", r".full.\1", url, flags=re.IGNORECASE)


def _extract_imgid(selected_images: Dict[str, Any], slot: str) -> Optional[str]:
    entries = selected_images.get(slot)
    if not isinstance(entries, list) or not entries:
        return None
    first = entries[0]
    if isinstance(first, dict) and first.get("imgid") is not None:
        return str(first["imgid"])
    return None


def _download_best_image(
    client: httpx.Client,
    code: str,
    imgid: Optional[str],
    fallback_url: str,
) -> Tuple[Optional[bytes], str]:
    """Prioritaskan foto asli tanpa crop (`{imgid}.jpg`), fallback ke URL penuh."""
    candidates: List[str] = []
    if imgid:
        candidates.append(f"{IMAGES_BASE_URL}/{_barcode_to_path(code)}/{imgid}.jpg")
    if fallback_url:
        full_url = _upgrade_to_full_url(fallback_url)
        candidates.append(full_url)
        if full_url != fallback_url:
            candidates.append(fallback_url)

    for url in candidates:
        try:
            resp = client.get(url)
            if resp.status_code != 200:
                continue
            if "image" not in resp.headers.get("content-type", "").lower():
                continue
            if len(resp.content) >= MIN_IMAGE_BYTES:
                return resp.content, url
        except httpx.HTTPError:
            continue
    return None, ""


def _format_brands(raw_brands: Any) -> str:
    if isinstance(raw_brands, list):
        cleaned = [re.sub(r"^[a-z]{2}:", "", str(b)).strip() for b in raw_brands]
        return ", ".join(b for b in cleaned if b)
    return str(raw_brands or "").strip()


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    headers = {"User-Agent": USER_AGENT, "Accept": "application/json"}
    timeout = httpx.Timeout(25.0, connect=10.0)

    query = (
        'countries:"en:indonesia" '
        'categories:"en:beverages" '
        'states:"en:nutrition-photo-selected"'
    )

    saved_rows: List[Dict[str, str]] = []
    seen_codes: Set[str] = set()
    downloaded_count = 0

    with httpx.Client(headers=headers, timeout=timeout, follow_redirects=True) as client:
        for page in range(1, MAX_PAGES + 1):
            if downloaded_count >= TARGET_IMAGES:
                break

            params = {
                "q": query,
                "page": str(page),
                "page_size": str(PAGE_SIZE),
                "fields": (
                    "code,product_name,brands,selected_images,"
                    "image_nutrition_url,image_ingredients_url"
                ),
            }
            print(f"[INFO] Mengambil produk minuman Indonesia halaman {page}...", flush=True)
            try:
                resp = client.get(SEARCH_API_URL, params=params)
                resp.raise_for_status()
                hits = resp.json().get("hits", [])
            except Exception as exc:
                print(f"[ERROR] Gagal mengambil halaman {page}: {exc}", flush=True)
                break

            if not hits:
                break

            for prod in hits:
                if downloaded_count >= TARGET_IMAGES:
                    break

                code = str(prod.get("code") or "").strip()
                # Prioritaskan barcode produk Indonesia (awalan 899) agar label sesuai format BPOM
                if not code.startswith("899") or code in seen_codes:
                    continue
                seen_codes.add(code)

                name = str(prod.get("product_name") or "").strip() or "minuman"
                brands = _format_brands(prod.get("brands"))
                slug = _slugify(f"{brands}_{name}" if brands else name)
                selected = prod.get("selected_images") or {}

                used_imgids: Set[str] = set()
                slots = [
                    ("nutrition", str(prod.get("image_nutrition_url") or "").strip()),
                    ("ingredients", str(prod.get("image_ingredients_url") or "").strip()),
                ]

                for slot, fallback_url in slots:
                    if downloaded_count >= TARGET_IMAGES:
                        break
                    imgid = _extract_imgid(selected, slot)
                    if not imgid and not fallback_url:
                        continue
                    # Jika foto gizi & komposisi berasal dari imgid yang sama, cukup unduh 1 kali
                    if imgid and imgid in used_imgids:
                        continue

                    data, used_url = _download_best_image(client, code, imgid, fallback_url)
                    if data is None:
                        continue

                    if imgid:
                        used_imgids.add(imgid)

                    filename = f"off_{code}_{slug}_{slot}.jpg"
                    (OUTPUT_DIR / filename).write_bytes(data)

                    saved_rows.append(
                        {
                            "filename": filename,
                            "barcode": code,
                            "product_name": name,
                            "brands": brands,
                            "image_type": slot,
                            "source_url": used_url,
                            "license": "Open Food Facts (ODbL / CC-BY-SA)",
                        }
                    )
                    downloaded_count += 1
                    print(
                        f"  [{downloaded_count:02d}/{TARGET_IMAGES}] {filename} ({len(data) // 1024} KB)",
                        flush=True,
                    )
                    time.sleep(0.12)

    if saved_rows:
        with METADATA_CSV.open("w", newline="", encoding="utf-8") as fh:
            writer = csv.DictWriter(fh, fieldnames=list(saved_rows[0].keys()))
            writer.writeheader()
            writer.writerows(saved_rows)

    print("\n=== Selesai Mengunduh Sampel Open Food Facts Indonesia ===")
    print(f"Total produk unik (899) : {len(seen_codes)}")
    print(f"Total gambar tersimpan  : {downloaded_count}")
    print(f"Folder tujuan           : {OUTPUT_DIR}")
    print(f"Catatan sitasi CSV      : {METADATA_CSV}")


if __name__ == "__main__":
    main()
