"""
Skrip pemrosesan & pembagian ulang export Roboflow (`roboflow_export.zip`)
berdasarkan grup produk/barcode (anti data-leakage) untuk SadarGula YOLO11n.

Fungsi skrip ini:
1. Membaca seluruh gambar & label YOLO dari `ml_training/roboflow_export.zip`.
2. Mengaudit apakah split acak bawaan Roboflow memiliki produk yang bocor antar split.
3. Mengelompokkan gambar berdasarkan ID produk unik (barcode 899... atau sesi foto HP)
   lalu membagi ulang secara deterministik (seed=42): 70% train / 15% val / 15% test.
4. Menyimpan hasil bersih ke `ml_training/dataset_yolo/` dan mengemasnya menjadi
   `ml_training/dataset_yolo.zip` yang langsung siap diunggah ke Google Colab.

Cara menjalankan (dari root proyek `C:\\Dev\\sadargula`):
    .\\backend_api\\venv\\Scripts\\python.exe ml_training\\prepare_roboflow_split.py
"""

from collections import Counter, defaultdict
from pathlib import Path
import random
import re
import shutil
from typing import Dict, List, Set, Tuple
import zipfile

SEED = 42
TRAIN_RATIO = 0.70
VAL_RATIO = 0.15

BASE_DIR = Path(__file__).resolve().parent
ROBOFLOW_ZIP = BASE_DIR / "roboflow_export.zip"
OUTPUT_DIR = BASE_DIR / "dataset_yolo"
OUTPUT_ZIP = BASE_DIR / "dataset_yolo.zip"

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
BARCODE_RE = re.compile(r"off_(\d{8,14})_", re.IGNORECASE)
WHATSAPP_GROUP_RE = re.compile(r"WhatsApp[-_ ]Image[-_ ](\d{4}-\d{2}-\d{2})[-_ ]at[-_ ](\d{2}-\d{2})", re.IGNORECASE)


def _extract_product_group(filename: str) -> str:
    """Menentukan ID produk unik dari nama file agar 1 produk tidak pecah antar split."""
    barcode_match = BARCODE_RE.search(filename)
    if barcode_match:
        return f"barcode_{barcode_match.group(1)}"

    wa_match = WHATSAPP_GROUP_RE.search(filename)
    if wa_match:
        # Foto HP dari sesi menit yang sama (mis. 09-43 kaleng merah, 09-48 botol air mineral)
        return f"primer_hp_{wa_match.group(1)}_{wa_match.group(2)}"

    # Fallback: buang suffix .rf.<hash> dari Roboflow
    base = filename.split(".rf.")[0]
    return re.sub(r"_(nutrition|ingredients|jpg|jpeg|png)$", "", base, flags=re.IGNORECASE)


def _parse_class_names(yaml_text: str) -> List[str]:
    match = re.search(r"names\s*:\s*\[([^\]]+)\]", yaml_text)
    if match:
        raw = [part.strip().strip("'\"") for part in match.group(1).split(",")]
        return [name for name in raw if name]
    return ["ingredients", "nutrition_table"]


def _count_boxes_in_label(label_bytes: bytes) -> Counter:
    counts: Counter = Counter()
    text = label_bytes.decode("utf-8", errors="ignore").strip()
    if not text:
        return counts
    for line in text.splitlines():
        parts = line.strip().split()
        if parts and parts[0].isdigit():
            counts[int(parts[0])] += 1
    return counts


def _prepare_clean_output() -> None:
    if OUTPUT_DIR.exists():
        for child in OUTPUT_DIR.iterdir():
            if child.name == ".gitkeep":
                continue
            if child.is_dir():
                shutil.rmtree(child)
            else:
                child.unlink()
    for split in ("train", "val", "test"):
        (OUTPUT_DIR / split / "images").mkdir(parents=True, exist_ok=True)
        (OUTPUT_DIR / split / "labels").mkdir(parents=True, exist_ok=True)


def main() -> None:
    if not ROBOFLOW_ZIP.exists():
        print(f"[ERROR] File {ROBOFLOW_ZIP} tidak ditemukan.")
        return

    items: List[Tuple[str, str, bytes, bytes]] = []  # (orig_split, filename, img_bytes, lbl_bytes)
    orig_product_splits: Dict[str, Set[str]] = defaultdict(set)

    with zipfile.ZipFile(ROBOFLOW_ZIP, "r") as zf:
        names = set(zf.namelist())
        yaml_text = zf.read("data.yaml").decode("utf-8") if "data.yaml" in names else ""
        class_names = _parse_class_names(yaml_text)

        for entry in sorted(names):
            parts = entry.split("/")
            if len(parts) != 3 or parts[1] != "images":
                continue
            orig_split, _, img_name = parts
            if Path(img_name).suffix.lower() not in IMAGE_EXTS:
                continue

            lbl_entry = f"{orig_split}/labels/{Path(img_name).stem}.txt"
            lbl_bytes = zf.read(lbl_entry) if lbl_entry in names else b""
            img_bytes = zf.read(entry)

            group = _extract_product_group(img_name)
            orig_product_splits[group].add(orig_split)
            items.append((orig_split, img_name, img_bytes, lbl_bytes))

    leaked_products = [g for g, splits in orig_product_splits.items() if len(splits) > 1]
    print("=== Audit Split Bawaan Roboflow ===")
    print(f"Total gambar di zip        : {len(items)}")
    print(f"Total produk unik          : {len(orig_product_splits)}")
    print(f"Produk bocor antar split   : {len(leaked_products)}")
    if leaked_products:
        print(f"Contoh produk bocor        : {', '.join(leaked_products[:5])}")

    # Kelompokkan ulang seluruh gambar berdasarkan ID produk unik
    grouped: Dict[str, List[Tuple[str, bytes, bytes]]] = defaultdict(list)
    for _, img_name, img_bytes, lbl_bytes in items:
        grouped[_extract_product_group(img_name)].append((img_name, img_bytes, lbl_bytes))

    rng = random.Random(SEED)
    product_ids = sorted(grouped.keys())
    rng.shuffle(product_ids)

    total_groups = len(product_ids)
    n_train = max(1, round(total_groups * TRAIN_RATIO))
    n_val = max(1, round(total_groups * VAL_RATIO))
    if n_train + n_val >= total_groups:
        n_train = total_groups - 2
        n_val = 1

    split_groups = {
        "train": product_ids[:n_train],
        "val": product_ids[n_train : n_train + n_val],
        "test": product_ids[n_train + n_val :],
    }

    _prepare_clean_output()

    split_image_counts: Dict[str, int] = {}
    split_box_counts: Dict[str, Counter] = {}
    split_null_counts: Dict[str, int] = {}

    for split_name, group_list in split_groups.items():
        img_count = 0
        null_count = 0
        box_counter: Counter = Counter()

        for group_id in group_list:
            for img_name, img_bytes, lbl_bytes in grouped[group_id]:
                dst_img = OUTPUT_DIR / split_name / "images" / img_name
                dst_lbl = OUTPUT_DIR / split_name / "labels" / f"{Path(img_name).stem}.txt"
                dst_img.write_bytes(img_bytes)
                dst_lbl.write_bytes(lbl_bytes)

                img_count += 1
                counts = _count_boxes_in_label(lbl_bytes)
                if not counts:
                    null_count += 1
                box_counter.update(counts)

        split_image_counts[split_name] = img_count
        split_box_counts[split_name] = box_counter
        split_null_counts[split_name] = null_count

    # Tulis data.yaml yang kompatibel penuh dengan Google Colab & Ultralytics YOLO11
    names_yaml = "\n".join(f"  {idx}: {name}" for idx, name in enumerate(class_names))
    yaml_content = (
        "# Dataset SadarGula YOLO11n (Split per Produk - Anti Data-Leakage)\n"
        "path: .\n"
        "train: train/images\n"
        "val: val/images\n"
        "test: test/images\n\n"
        "names:\n"
        f"{names_yaml}\n"
    )
    (OUTPUT_DIR / "data.yaml").write_text(yaml_content, encoding="utf-8")

    # Kemas menjadi dataset_yolo.zip siap unggah ke Google Colab
    if OUTPUT_ZIP.exists():
        OUTPUT_ZIP.unlink()
    with zipfile.ZipFile(OUTPUT_ZIP, "w", compression=zipfile.ZIP_DEFLATED) as out_zf:
        for file_path in sorted(OUTPUT_DIR.rglob("*")):
            if file_path.is_file() and file_path.name != ".gitkeep":
                arcname = file_path.relative_to(OUTPUT_DIR)
                out_zf.write(file_path, arcname=str(arcname))

    print("\n=== Hasil Split Ulang Anti Data-Leakage (Seed=42) ===")
    print(f"Kelas ({len(class_names)}) : " + ", ".join(f"{i}:{n}" for i, n in enumerate(class_names)))
    for split_name in ("train", "val", "test"):
        boxes_str = ", ".join(
            f"{class_names[i]}={split_box_counts[split_name][i]}"
            for i in range(len(class_names))
        )
        print(
            f"- {split_name:<5}: {len(split_groups[split_name]):2d} produk | "
            f"{split_image_counts[split_name]:2d} gambar (null={split_null_counts[split_name]}) | "
            f"anotasi: {boxes_str}"
        )
    print(f"\nFile siap unggah ke Colab : {OUTPUT_ZIP} ({OUTPUT_ZIP.stat().st_size // (1024 * 1024)} MB)")


if __name__ == "__main__":
    main()
