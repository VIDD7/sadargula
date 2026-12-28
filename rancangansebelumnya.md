# SadarGula — `plan.md`

> **Dokumen Konteks & Rencana Kerja** untuk melanjutkan pengembangan aplikasi **SadarGula** (Flutter + FastAPI + Firebase).
> Dirancang sebagai *single source of truth* agar pengembangan di workspace baru / Antigravity tetap konsisten.

---

## 1. Tujuan Proyek
**SadarGula** adalah aplikasi mobile edukasi untuk membantu pengguna memahami kandungan gula pada minuman kemasan melalui:
1. **Pemindaian label Informasi Nilai Gizi & komposisi** via kamera langsung atau galeri (serta opsi input manual).
2. **Simulasi visual takaran gula** di dalam botol/wadah berdasarkan data gizi dan batas gula harian personal (acuan **AHA**).
3. **Riwayat & perbandingan** hasil scan (2 minuman berdampingan) yang tersimpan per akun pengguna.
4. **Wawasan / Insight** berisi materi edukasi terkurasi (ID/EN) dan asisten chat **Tanya AI** yang dibatasi khusus topik gula minuman kemasan, cara membaca label gizi, pemanis tersembunyi, dan batas harian.

---

## 2. Arsitektur & Alur Sistem

```text
[Flutter App] (C:\Dev\sadargula)
  ├── Auth (Firebase Auth) & Profil (Cloud Firestore: users/{uid})
  ├── MainShell (IndexedStack — 5 Tab Simetris)
  │     ├── [0] Beranda       (lib/screens/home/home_screen.dart)
  │     ├── [1] Riwayat       (lib/screens/history/history_screen.dart + compare_tab.dart)
  │     ├── [2] Simulasikan   (lib/screens/simulate/scan_screen.dart — kamera aktif hanya saat tab 2)
  │     ├── [3] Wawasan       (lib/screens/insight/insight_screen.dart: Materi & Tanya AI)
  │     └── [4] Profil        (lib/screens/profile/profile_screen.dart)
  ├── Pipeline Scanning (CV / OCR)
  │     ├── Live preview kamera (`camera: ^0.12.2`) + Galeri (`image_picker`)
  │     ├── Pratinjau foto sementara (cache foto kamera dihapus saat kembali dari preview)
  │     ├── Target CV/OCR: YOLO11n (.tflite) + ML Kit OCR -> POST /parse-nutrition
  │     └── Konfirmasi / Edit Manual -> ResultScreen (Simulasi Botol) -> Firestore scan_history
  ├── Sinkronisasi Riwayat (Cloud Firestore: users/{uid}/scan_history)
  │     └── Snapshot teks/angka saja (`DrinkSimulation.toMap()`), TANPA foto
  └── Tanya AI (HTTP ke FastAPI Backend -> LLM API)
        └── Guardrail topik & medis di `backend_api/app/chat_service.py`
```

---

## 3. Tech Stack & Environment
- **Frontend:** Flutter (Dart `3.14.0` / cabang Flutter terbaru), `provider`, `camera: ^0.12.2`, `image_picker`, Firebase Auth, Cloud Firestore.
- **Backend API:** Python `3.10.11` (`.\backend_api\venv\Scripts\python.exe`), **FastAPI**, `httpx` (akses LLM API untuk Tanya AI), `uvicorn`.
- **Database & Auth:** Firebase Authentication + Cloud Firestore (`users/{uid}` dan subkoleksi `users/{uid}/scan_history`).
- **Environment Lokal:** Windows (`C:\Dev\sadargula`), pengujian di HP fisik Android (`2201117TY`) dengan forwarding `adb reverse tcp:8000 tcp:8000`.
- **Catatan Environment VS Code:** Gunakan interpreter `.\backend_api\venv\Scripts\python.exe` (folder `.venv` atau `venv` lain di root proyek tidak dipakai backend).

---

## 4. Struktur Folder Utama

```text
sadargula/
├── android/app/src/main/AndroidManifest.xml   # Izin CAMERA & uses-feature required="false"
├── backend_api/
│   ├── venv/                                  # Virtual env Python aktif (3.10.11)
│   ├── .env / .env.example
│   ├── requirements.txt
│   └── app/
│       ├── __init__.py
│       ├── main.py                            # Entrypoint FastAPI
│       ├── config.py                          # Konfigurasi environment
│       ├── schemas.py                         # Skema request/response
│       ├── chat_service.py                    # Layanan Tanya AI + guardrail ruang lingkup
│       ├── parser.py                          # Rencana parser hasil OCR label nutrisi
│       └── verification_service.py
├── lib/
│   ├── core/
│   │   ├── constants/app_colors.dart
│   │   └── utils/aha_calculator.dart
│   ├── mock/mock_data.dart
│   ├── models/
│   │   ├── bottle_layer.dart
│   │   ├── chat_models.dart
│   │   ├── drink_simulation.dart              # toMap() / fromMap() siap Firestore
│   │   └── user_profile.dart
│   ├── providers/app_state.dart
│   ├── repositories/
│   │   └── simulation_repository.dart         # CRUD Firestore users/{uid}/scan_history
│   ├── widgets/
│   │   ├── app_bottom_nav.dart
│   │   └── segmented_toggle.dart
│   └── screens/
│       ├── main_shell.dart                    # IndexedStack 5 tab
│       ├── home/home_screen.dart
│       ├── history/
│       │   ├── history_screen.dart
│       │   └── compare_tab.dart
│       ├── simulate/
│       │   ├── scan_screen.dart               # Live camera + gallery + manual input
│       │   ├── scan_preview_screen.dart       # Pratinjau foto sementara + review angka
│       │   ├── edit_composition_screen.dart
│       │   └── result_screen.dart
│       ├── insight/
│       │   ├── insight_screen.dart
│       │   ├── articles_tab.dart
│       │   ├── article_detail_screen.dart
│       │   └── ask_ai_tab.dart                # Chat UI + drawer riwayat + welcome chips
│       └── profile/
│           ├── profile_screen.dart
│           └── edit_profile_screen.dart
├── pubspec.yaml                               # camera: ^0.12.2
└── plan.md
```

---

## 5. Keputusan Penting (Jangan Diubah Tanpa Konfirmasi)
1. **Validasi Backend Reset Sandi Dibatalkan:** Jangan menambahkan validasi DNS MX / `firebase-admin` di FastAPI. Biarkan memakai alur reset sandi bawaan Firebase Auth agar sederhana dan minim kode.
2. **Privasi Foto Scan:** Foto label **tidak boleh** disimpan ke Cloud Firestore atau server. Hanya dipakai sebagai pratinjau sementara di `ScanPreviewScreen`; file cache kamera dihapus saat kembali.
3. **Tanpa "Total Simulasi Hari Ini" di Beranda:** Memindai label tidak berarti pengguna benar-benar membeli atau meminum produk tersebut, jadi jangan dijumlahkan sebagai asupan harian.
4. **Pemisahan Peran `Beranda` vs `Wawasan / Insight`:** Konten lengkap `Materi` dan ruang chat `Tanya AI` tetap berada di tab `Wawasan / Insight` (index `3`) agar `Beranda` tidak padat dan 5 tab bottom nav tetap simetris.
5. **Prinsip UX Beranda (Palet Pastel Lembut):**
   - Latar gradien lembut mint–lavender–putih (`_bgMistMint`, `_bgMistLavender`, `#FAFAFC`) dengan aksen *sage, slate, blush, sand* tanpa outline hitam tebal yang kaku.
   - Header: Avatar profil (tap -> tab `Profil`) + sapaan (`Halo, [Nama]`).
   - Bar info AHA tunggal: **`Batas konsumsi gula harianmu adalah [X]`** (ID) / **`Your daily sugar limit is [X]`** (EN).
   - **Dihapus dari Beranda:** tombol switch `g`/`sdt` kanan atas (cukup di Pengaturan/Profil), kolom *search*, pill usia/berat/gender, tombol & ikon pensil *Ubah data diri*, link `Riwayat` / `Insight` di samping judul section, persenan AHA di dalam panel detail panduan gula, serta 5 bar horizontal tambahan di bawah chip.
   - **Panduan kadar gula:** 5 chip memakai `Wrap` (`0 g · Bebas` s.d. `>20 g · Sangat tinggi`) sehingga tidak pernah terpotong, penanda cukup titik warna di dalam chip, default aktif di kategori **Sedang**.
   - **Mulai cepat:** 4 kartu pastel horizontal (`Scan Label`, `Tanya AI`, `Bandingkan`, `Materi`).
   - **Terakhir di-scan:** maksimal **4** riwayat terbaru (0: *empty state* `"Belum ada riwayat scanning"`, 1: 1 kartu penuh, 2–4: geser horizontal).
   - **Wawasan / Insight:** carousel kartu pastel horizontal, judul otomatis selaras bahasa (`Wawasan` untuk ID, `Insight` untuk EN).
6. **UI Tanya AI:** Badge mode `llm_api` disembunyikan; teks loading menggunakan **`Memproses permintaan...`**; drawer riwayat offscreen wajib dibungkus **`ExcludeSemantics(excluding: !_drawerOpen)`** agar tidak memicu assertion `!semantics.parentDataDirty`.

---

## 6. Status Progres Saat Ini

### Selesai & Berfungsi
- [x] **Izin & Paket Kamera:** `camera: ^0.12.2` di `pubspec.yaml` dan izin `CAMERA` di `AndroidManifest.xml`.
- [x] **Live Camera & Galeri (`scan_screen.dart`, `scan_preview_screen.dart`):** sadar-tab (`currentTabIndex == 2`), sadar *lifecycle* Android (`WidgetsBindingObserver`), *flash/torch*, ganti kamera, *capture*, galeri (`image_picker`), *error/retry* saat izin ditolak, dan cleanup file cache foto kamera.
- [x] **Repository Firestore (`lib/repositories/simulation_repository.dart`):** method `fetchHistory(uid)`, `saveSimulation(uid, drink)`, dan `deleteSimulation(uid, simulationId)` pada `users/{uid}/scan_history`.
- [x] **Model `DrinkSimulation` (`lib/models/drink_simulation.dart`):** sudah memiliki `toMap()` dan `fromMap()` tanpa foto.
- [x] **Perbaikan `ask_ai_tab.dart`:** badge `llm_api` dihapus, *welcome view* + 4 chip saran ditambahkan, bug duplikasi `Container(width: double.infinity)` di dalam `Row` disclaimer diperbaiki, `ExcludeSemantics` ditambahkan pada drawer.
- [x] **Revisi UI `home_screen.dart`:** sudah sesuai seluruh keputusan UX & visual di Bagian 5.

### Belum Selesai (Prioritas Berikutnya)
- [ ] **Phase 1 — Audit & Penyempurnaan `Tanya AI` (`backend_api/app/`)**
  - Audit `config.py`, `schemas.py`, dan `chat_service.py`.
  - Pertajam *system prompt* agar jawaban akurat, ringkas, rapi di layar HP, dan konsisten dengan bahasa pengguna (`ID`/`EN`).
  - Pastikan konteks minuman aktif (`activeResult`) dan batas gula AHA pengguna terintegrasi baik.
  - Evaluasi guardrail medis & *off-topic* untuk meminimalkan *false positive* atau *prompt injection*.
- [ ] **Phase 2 — Sinkronisasi Riwayat Scanning ke Cloud Firestore**
  - Sambungkan `SimulationRepository` ke `AppState` dan `lib/screens/history/history_screen.dart` untuk menggantikan `MockData.sampleHistory()`.
  - Pastikan kartu **Terakhir di-scan** di `Beranda` dan tab `Bandingkan` membaca data permanen per `uid`.
- [ ] **Phase 3 — Integrasi Computer Vision & OCR**
  - Lengkapi dokumentasi dataset & model **YOLO11n (`.tflite`)** (jumlah kelas, metrik, lokasi aset model).
  - Sambungkan pipeline deteksi area label + **ML Kit OCR** ke endpoint **`POST /parse-nutrition`** (`backend_api/app/parser.py`).
  - Ganti `_buildDraft()` di `scan_screen.dart` yang saat ini masih memakai sampel lokal `MockData.sampleHistory()`.
- [ ] **Phase 4 — Poles Konsistensi UI Global**
  - Selaraskan label bahasa Indonesia di `app_strings.dart` (`Insight` -> `Wawasan`, `Profile` -> `Profil` di *bottom navigation*).
  - Terapkan palet pastel lembut & *floating pill bottom nav* secara konsisten ke layar lain bila diperlukan.
  - Verifikasi & hapus folder `.venv`/`venv` di root jika tidak dipakai.

---

## 7. Panduan Cepat di Workspace Baru (Antigravity)

```powershell
cd C:\Dev\sadargula

# 1. Aktifkan port forwarding FastAPI ke HP fisik Android
adb reverse tcp:8000 tcp:8000

# 2. Baca file backend AI untuk Phase 1 (Audit & Penyempurnaan)
Get-Content backend_api\app\config.py
Get-Content backend_api\app\schemas.py
Get-Content backend_api\app\chat_service.py
Get-Content backend_api\app\parser.py

# 3. Analisis kode Dart
flutter analyze lib\screens\home\home_screen.dart lib\screens\insight\ask_ai_tab.dart lib\screens\simulate\scan_screen.dart

# 4. Build penuh Flutter (wajib setelah perubahan plugin native seperti camera)
flutter run
```

**Catatan untuk agen di workspace baru:**
- Saat mengedit `scan_screen.dart`, pastikan logika *lifecycle* kamera sadar-tab (`currentTabIndex == 2`) dan guard `_isInitializing`/`_isPickingImage` tetap dipertahankan.
- Saat mengedit `ask_ai_tab.dart`, pastikan tidak ada `Container(width: double.infinity)` langsung di dalam `Row` dan tetap bungkus drawer offscreen dengan `ExcludeSemantics`.
- Jangan menambahkan fitur tracker konsumsi harian atau validasi backend reset sandi kecuali diminta ulang oleh user.
