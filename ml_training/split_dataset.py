"""
Skrip pembagi dataset YOLO11n anti data-leakage untuk proyek SadarGula.

Aturan ilmiah yang diterapkan:
1. Foto primer (`raw_samples/primer_kamera_hp/<nama_produk>/`) dibagi BERDASARKAN
   grup produk (bukan acak per foto) ke train (70%), val (15%), dan test (15%).
2. Foto sekunder dari internet (`raw_samples/sekunder_internet/`) HANYA masuk ke
   split `train`, agar evaluasi `val` dan `test` tetap 100% mencerminkan kondisi
   kamera HP asli (bebas domain shift).
3. Hanya gambar yang sudah memiliki file label `.txt` pasangan yang dimasukkan.

Cara menjalankan (dari folder `C:\\Dev\\sadargula`):
    .\\backend_api\\venv\\Scripts\\python.exe ml_training\\split_dataset.py
"""

from pathlib import Path
import random
import shutil
from typing import Dict, List, Tuple

SEED = 42
TRAIN_RATIO = 0.70
VAL_RATIO = 0.15
# Sisa 0.15 otomatis untuk test

IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
CLASS_NAMES = ["nutrition_table", "ingredients"]

BASE_DIR = Path(__file__).resolve().parent
PRIMER_DIR = BASE_DIR / "raw_samples" / "primer_kamera_hp"
SEKUNDER_DIR = BASE_DIR / "raw_samples" / "sekunder_internet"
OUTPUT_DIR = BASE_DIR / "dataset_yolo"


def _collect_labeled_pairs(folder: Path) -> List[Tuple[Path, Path]]:
    """Mengambil pasangan (gambar, file_label.txt) di dalam folder tertentu."""
    pairs: List[Tuple[Path, Path]] = []
    if not folder.exists():
        return pairs

    for path in sorted(folder.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in IMAGE_EXTENSIONS:
            continue
        label_path = path.with_suffix(".txt")
        if label_path.exists():
            pairs.append((path, label_path))
    return pairs


def _group_primer_by_product(root: Path) -> Dict[str, List[Tuple[Path, Path]]]:
    """Mengelompokkan foto primer berdasarkan subfolder produk (atau prefix nama file)."""
    groups: Dict[str, List[Tuple[Path, Path]]] = {}
    if not root.exists():
        return groups

    for img_path, lbl_path in _collect_labeled_pairs(root):
        rel = img_path.relative_to(root)
        if len(rel.parts) > 1:
            # Jika ditaruh di subfolder, mis. primer_kamera_hp/teh_pucuk/01.jpg
            group_key = rel.parts[0].lower()
        else:
            # Jika langsung di root, pakai awalan sebelum "_" terakhir (mis. teh_pucuk_01.jpg -> teh_pucuk)
            stem = img_path.stem.lower()
            parts = stem.rsplit("_", 1)
            group_key = parts[0] if len(parts) == 2 and parts[1].isdigit() else stem

        groups.setdefault(group_key, []).append((img_path, lbl_path))
    return groups


def _prepare_output_dirs() -> None:
    """Membersihkan folder output lama lalu membuat struktur standar YOLO."""
    for split in ("train", "val", "test"):
        for sub in ("images", "labels"):
            target = OUTPUT_DIR / split / sub
            if target.exists():
                shutil.rmtree(target)
            target.mkdir(parents=True, exist_ok=True)


def _copy_pairs(
    pairs: List[Tuple[Path, Path]],
    split: str,
    prefix: str,
) -> int:
    count = 0
    for idx, (img_path, lbl_path) in enumerate(pairs, start=1):
        safe_name = f"{prefix}_{idx:03d}_{img_path.stem}"
        dst_img = OUTPUT_DIR / split / "images" / f"{safe_name}{img_path.suffix.lower()}"
        dst_lbl = OUTPUT_DIR / split / "labels" / f"{safe_name}.txt"
        shutil.copy2(img_path, dst_img)
        shutil.copy2(lbl_path, dst_lbl)
        count += 1
    return count


def _write_data_yaml() -> Path:
    yaml_path = OUTPUT_DIR / "data.yaml"
    content = (
        "# Konfigurasi dataset YOLO11n — SadarGula\n"
        "path: .\n"
        "train: train/images\n"
        "val: val/images\n"
        "test: test/images\n\n"
        "names:\n"
        "  0: nutrition_table\n"
        "  1: ingredients\n"
    )
    yaml_path.write_text(content, encoding="utf-8")
    return yaml_path


def main() -> None:
    primer_groups = _group_primer_by_product(PRIMER_DIR)
    sekunder_pairs = _collect_labeled_pairs(SEKUNDER_DIR)

    if not primer_groups and not sekunder_pairs:
        print(
            "[INFO] Belum ditemukan pasangan gambar + label .txt di ml_training/raw_samples/.\n"
            "Langkah:\n"
            "1. Simpan foto kamera HP di ml_training/raw_samples/primer_kamera_hp/<nama_produk>/\n"
            "2. Anotasi label (format YOLO .txt) menggunakan LabelImg / CVAT / Roboflow\n"
            "3. Jalankan ulang skrip ini."
        )
        return

    if len(primer_groups) < 3:
        print(
            f"[PERINGATAN] Jumlah grup produk primer baru {len(primer_groups)}. "
            "Minimal 3 produk berbeda dibutuhkan agar train/val/test terisi semua "
            "(disarankan 30-50 produk untuk akurasi penelitian yang baik)."
        )

    rng = random.Random(SEED)
    product_names = sorted(primer_groups.keys())
    rng.shuffle(product_names)

    total_products = len(product_names)
    n_train = max(1, round(total_products * TRAIN_RATIO))
    n_val = max(1, round(total_products * VAL_RATIO)) if total_products >= 3 else 0
    if n_train + n_val >= total_products and total_products >= 3:
        n_train = total_products - 2
        n_val = 1

    train_products = product_names[:n_train]
    val_products = product_names[n_train : n_train + n_val]
    test_products = product_names[n_train + n_val :]

    _prepare_output_dirs()

    counts = {"train": 0, "val": 0, "test": 0}
    for product in train_products:
        counts["train"] += _copy_pairs(primer_groups[product], "train", f"primer_{product}")
    for product in val_products:
        counts["val"] += _copy_pairs(primer_groups[product], "val", f"primer_{product}")
    for product in test_products:
        counts["test"] += _copy_pairs(primer_groups[product], "test", f"primer_{product}")

    # Foto sekunder (internet) HANYA masuk ke train agar test set tetap murni kamera HP
    sekunder_added = _copy_pairs(sekunder_pairs, "train", "sekunder")
    counts["train"] += sekunder_added

    yaml_path = _write_data_yaml()

    print("=== Ringkasan Split Dataset SadarGula (Anti Data-Leakage) ===")
    print(f"Seed acak        : {SEED}")
    print(f"Produk primer    : {total_products} (train={len(train_products)}, val={len(val_products)}, test={len(test_products)})")
    print(f"Gambar train     : {counts['train']} (termasuk {sekunder_added} foto sekunder)")
    print(f"Gambar val       : {counts['val']} (100% primer kamera HP)")
    print(f"Gambar test      : {counts['test']} (100% primer kamera HP)")
    print(f"File config YOLO : {yaml_path}")


if __name__ == "__main__":
    main()
