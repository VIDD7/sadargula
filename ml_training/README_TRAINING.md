# Panduan Training Model YOLO11n — SadarGula (Phase 3A)

Folder ini disiapkan untuk menyimpan sampel foto kemasan minuman, membagi dataset secara ilmiah (bebas *data leakage*), dan melatih model **YOLO11n (`.tflite`)** di Google Colab.

## 1. Struktur Folder Sampel

```text
ml_training/
├── raw_samples/
│   ├── primer_kamera_hp/        # Foto kamera HP sendiri (buat 1 subfolder per produk!)
│   │   ├── teh_pucuk/
│   │   ├── susu_uht_cokelat/
│   │   └── ...
│   └── sekunder_internet/       # Opsional: foto pelengkap dari internet (HANYA masuk train)
├── dataset_yolo/                # Dihasilkan otomatis oleh split_dataset.py
├── split_dataset.py             # Pembagi train/val/test per grup produk
└── train_yolo11n_colab.ipynb    # Notebook training & export .tflite untuk Google Colab
```

> **Catatan GitHub:** Semua file gambar (`.jpg`, `.png`, `.webp`), label `.txt`, dan bobot model (`.pt`, `.tflite`) di dalam folder ini sudah di-ignore di `.gitignore` supaya repo GitHub tetap ringan.

---

## 2. Langkah Pengumpulan & Anotasi Dataset

1. **Taruh foto kamera HP asli** di `raw_samples/primer_kamera_hp/<nama_produk>/` (target: 30–50 produk berbeda, 5–7 foto per produk = ±200–300 foto).
2. *(Opsional)* Jika menambah foto dari internet, taruh di `raw_samples/sekunder_internet/`. Pilih foto **kemasan minuman Indonesia** (format BPOM *Informasi Nilai Gizi*), bukan katalog luar negeri. Skrip `split_dataset.py` memastikan foto internet **tidak pernah masuk** ke `val` maupun `test`.
3. **Anotasi (*labeling*) 2 kelas saja** dengan format **YOLO (`.txt`)** (pakai **Roboflow**, **LabelImg**, atau **CVAT**):
   - `0`: `nutrition_table` (kotak mengelilingi seluruh tabel *Informasi Nilai Gizi*)
   - `1`: `ingredients` (kotak mengelilingi seluruh teks *Komposisi*)
   - Simpan file `.txt` tepat di sebelah file gambarnya (nama file sama, mis. `foto01.jpg` dan `foto01.txt`).
   - *(Jika memakai Roboflow, kamu bisa langsung export format **YOLOv11**—pastikan di Roboflow pembagian `train/valid/test` dilakukan **per produk**, bukan acak per foto.)*

---

## 3. Bagi Dataset Secara Ilmiah (Anti *Data Leakage*)

Jalankan dari root proyek `C:\Dev\sadargula`:

```powershell
.\backend_api\venv\Scripts\python.exe ml_training\split_dataset.py
```

Skrip akan menghasilkan `ml_training\dataset_yolo\` berisi `train/`, `val/`, `test/`, dan `data.yaml`, serta mencetak ringkasan statistik untuk tabel laporanmu.

---

## 4. Training & Export `.tflite` di Google Colab

1. Kompres folder `ml_training\dataset_yolo\` menjadi `dataset_yolo.zip`.
2. Buka [Google Colab](https://colab.research.google.com/) -> **File -> Upload notebook** -> pilih `ml_training\train_yolo11n_colab.ipynb`.
3. Ubah runtime ke **T4 GPU** (**Runtime -> Change runtime type -> T4 GPU**).
4. Jalankan sel 1 sampai sel 5 secara berurutan.
5. Catat hasil metrik **Test Set** (`Precision`, `Recall`, `mAP@50`, `mAP@50-95`) dan simpan grafik `results.png` + `confusion_matrix.png` dari folder `runs_sadargula/yolo11n_label_v1/` untuk Bab Hasil Penelitian.
6. Setelah file `best_float16.tflite` terunduh, salin ke:
   `C:\Dev\sadargula\assets\models\yolo11n_label.tflite`
   lalu lanjut ke **Phase 3C** (integrasi TFLite di Flutter).
