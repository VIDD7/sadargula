"""
Generator dokumen Word (.docx) rangkuman penelitian, arsitektur, eksperimen YOLO11n,
dan checklist laporan/jurnal untuk tim pengembang SadarGula.

Cara menjalankan (dari root proyek `C:\\Dev\\sadargula`):
    .\\backend_api\\venv\\Scripts\\python.exe docs\\build_research_docx.py
"""

from pathlib import Path
from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn
from docx.shared import Cm, Pt, RGBColor

OUTPUT_PATH = Path(__file__).resolve().parent / "Dokumentasi_Penelitian_SadarGula.docx"


def _set_cell_bg(cell, hex_color: str) -> None:
    shading = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{hex_color}"/>')
    cell._tc.get_or_add_tcPr().append(shading)


def _set_table_borders(table, color: str = "D0D7DE") -> None:
    tbl_pr = table._tbl.tblPr
    borders = parse_xml(
        f'<w:tblBorders {nsdecls("w")}>'
        f'  <w:top w:val="single" w:sz="4" w:space="0" w:color="{color}"/>'
        f'  <w:bottom w:val="single" w:sz="4" w:space="0" w:color="{color}"/>'
        f'  <w:left w:val="single" w:sz="4" w:space="0" w:color="{color}"/>'
        f'  <w:right w:val="single" w:sz="4" w:space="0" w:color="{color}"/>'
        f'  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="{color}"/>'
        f'  <w:insideV w:val="single" w:sz="4" w:space="0" w:color="{color}"/>'
        f"</w:tblBorders>"
    )
    tbl_pr.append(borders)


def _add_heading_1(doc: Document, text: str) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(14)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.keep_with_next = True
    run = p.add_run(text)
    run.bold = True
    run.font.size = Pt(13.5)
    run.font.color.rgb = RGBColor(0x16, 0x24, 0x36)

    # Garis bawah halus pada setiap Bab utama
    p_pr = p._p.get_or_add_pPr()
    p_bdr = OxmlElement("w:pBdr")
    bottom = OxmlElement("w:bottom")
    bottom.set(qn("w:val"), "single")
    bottom.set(qn("w:sz"), "6")
    bottom.set(qn("w:space"), "3")
    bottom.set(qn("w:color"), "CBD5E1")
    p_bdr.append(bottom)
    p_pr.append(p_bdr)


def _add_heading_2(doc: Document, text: str) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(10)
    p.paragraph_format.space_after = Pt(4)
    p.paragraph_format.keep_with_next = True
    run = p.add_run(text)
    run.bold = True
    run.font.size = Pt(11.5)
    run.font.color.rgb = RGBColor(0x2B, 0x45, 0x60)


def _add_body(doc: Document, text: str, bold_prefix: str = "") -> None:
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(5)
    p.paragraph_format.line_spacing = 1.25
    if bold_prefix:
        r_pre = p.add_run(bold_prefix)
        r_pre.bold = True
        r_pre.font.size = Pt(10.5)
    run = p.add_run(text)
    run.font.size = Pt(10.5)
    run.font.color.rgb = RGBColor(0x1F, 0x29, 0x37)


def _add_bullet(doc: Document, bold_prefix: str, text: str) -> None:
    p = doc.add_paragraph(style="List Bullet")
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(3)
    p.paragraph_format.line_spacing = 1.22
    if bold_prefix:
        r_pre = p.add_run(bold_prefix)
        r_pre.bold = True
        r_pre.font.size = Pt(10.2)
    run = p.add_run(text)
    run.font.size = Pt(10.2)
    run.font.color.rgb = RGBColor(0x1F, 0x29, 0x37)


def _add_callout(doc: Document, title: str, text: str, bg_hex: str = "F0F6F4") -> None:
    table = doc.add_table(rows=1, cols=1)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    cell = table.cell(0, 0)
    _set_cell_bg(cell, bg_hex)
    _set_table_borders(table, color="C7DBD4")
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(4)
    p.paragraph_format.line_spacing = 1.22
    r_title = p.add_run(f"{title}\n")
    r_title.bold = True
    r_title.font.size = Pt(10.5)
    r_title.font.color.rgb = RGBColor(0x1E, 0x46, 0x3A)
    r_body = p.add_run(text)
    r_body.font.size = Pt(10)
    r_body.font.color.rgb = RGBColor(0x1F, 0x29, 0x37)
    doc.add_paragraph().paragraph_format.space_after = Pt(2)


def _add_styled_table(doc: Document, headers, rows) -> None:
    table = doc.add_table(rows=len(rows) + 1, cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    _set_table_borders(table)

    for col_idx, header in enumerate(headers):
        cell = table.cell(0, col_idx)
        _set_cell_bg(cell, "1E293B")
        p = cell.paragraphs[0]
        p.paragraph_format.space_before = Pt(4)
        p.paragraph_format.space_after = Pt(4)
        run = p.add_run(header)
        run.bold = True
        run.font.size = Pt(9.5)
        run.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    for row_idx, row_data in enumerate(rows, start=1):
        bg = "F8FAFC" if row_idx % 2 == 0 else "FFFFFF"
        for col_idx, val in enumerate(row_data):
            cell = table.cell(row_idx, col_idx)
            _set_cell_bg(cell, bg)
            p = cell.paragraphs[0]
            p.paragraph_format.space_before = Pt(3)
            p.paragraph_format.space_after = Pt(3)
            run = p.add_run(str(val))
            run.font.size = Pt(9.5)
            run.font.color.rgb = RGBColor(0x1F, 0x29, 0x37)

    doc.add_paragraph().paragraph_format.space_after = Pt(2)


def build_document() -> Path:
    doc = Document()

    # Pengaturan margin A4 standar laporan akademik
    for section in doc.sections:
        section.page_width = Cm(21.0)
        section.page_height = Cm(29.7)
        section.top_margin = Cm(2.3)
        section.bottom_margin = Cm(2.3)
        section.left_margin = Cm(2.5)
        section.right_margin = Cm(2.3)

    normal_style = doc.styles["Normal"]
    normal_style.font.name = "Calibri"
    normal_style.font.size = Pt(10.5)

    # ===== HEADER / COVER RINGKAS =====
    title_p = doc.add_paragraph()
    title_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    title_p.paragraph_format.space_after = Pt(4)
    r_t = title_p.add_run("DOKUMENTASI TEKNIS & HASIL PENELITIAN\nAPLIKASI SADARGULA")
    r_t.bold = True
    r_t.font.size = Pt(17)
    r_t.font.color.rgb = RGBColor(0x0F, 0x17, 0x2A)

    sub_p = doc.add_paragraph()
    sub_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    sub_p.paragraph_format.space_after = Pt(12)
    r_sub = sub_p.add_run(
        "Deteksi Label Informasi Nilai Gizi Minuman Kemasan Berbasis YOLO11n LiteRT, "
        "ML Kit OCR, Hybrid Parser, dan Visualisasi Fisika Takaran Gula\n"
        "Bahan Wajib Penyusunan Laporan Tugas Besar & Artikel Jurnal"
    )
    r_sub.italic = True
    r_sub.font.size = Pt(10.5)
    r_sub.font.color.rgb = RGBColor(0x47, 0x55, 0x69)

    _add_styled_table(
        doc,
        ["Atribut Proyek", "Informasi Aktual"],
        [
            ["Nama Sistem", "SadarGula (Aplikasi Mobile Edukasi Literasi Gula Minuman Kemasan)"],
            ["Repository GitHub", "https://github.com/VIDD7/sadargula.git (Branch: main)"],
            ["Frontend Mobile", "Flutter (Dart 3.14.0), Provider, Camera 0.12.2, Image Picker 1.2.4"],
            ["Computer Vision & OCR", "YOLO11n LiteRT (FP32, 10,2 MB, tflite_flutter 0.12.1) + Google ML Kit OCR 1.0.3"],
            ["Backend API", "Python 3.10.11, FastAPI, Uvicorn, HTTPX, Pydantic v2, Hybrid LLM (gemini-3.5-flash-lite)"],
            ["Autentikasi & Database", "Firebase Authentication & Cloud Firestore (users/{uid} & users/{uid}/scan_history)"],
            ["Perangkat Uji Lapangan", "Xiaomi Redmi 2201117TY (Android 13), adb reverse tcp:8000"],
            ["Status Penyelesaian", "Phase 1, Phase 2, Phase 3 (3A–3C), dan Phase 4 selesai & terverifikasi"],
        ],
    )

    # ===== BAB 1 =====
    _add_heading_1(doc, "1. Landasan Ilmiah, Pedoman AHA, dan Batasan Domain")
    _add_body(
        doc,
        "SadarGula dirancang sebagai media literasi gizi visual (bukan alat diagnosis medis) "
        "untuk membantu konsumen memahami kandungan gula pada minuman kemasan di Indonesia. "
        "Seluruh perhitungan batas harian di aplikasi mengacu pada satu pedoman tunggal, yaitu "
        "American Heart Association (AHA) untuk batas konsumsi gula tambahan harian:"
    )
    _add_styled_table(
        doc,
        ["Kelompok Pengguna", "Batas Maksimal Gula Tambahan (AHA)", "Ekuivalen Sendok Teh (1 sdt = 4 g)"],
        [
            ["Usia < 2 tahun", "Hindari gula tambahan", "0 sdt"],
            ["Anak & Remaja (2–18 tahun)", "Maks. 25 gram / hari", "~6,25 sdt (~6 sdt)"],
            ["Wanita Dewasa (19+ tahun)", "Maks. 25 gram / hari", "~6,25 sdt (~6 sdt)"],
            ["Pria Dewasa (19+ tahun)", "Maks. 36 gram / hari", "9 sdt"],
        ],
    )

    _add_callout(
        doc,
        "Pencegahan Logical Fallacy (Wajib Dijelaskan di Bab Metodologi / Pembahasan):",
        "1. Equivocation Fallacy (Total Gula vs Gula Tambahan): Label Informasi Nilai Gizi BPOM di Indonesia "
        "umumnya mencantumkan 'Gula' (Total Gula) tanpa memisahkan 'Gula Tambahan'. Pada minuman non-susu "
        "dan non-sari buah murni (teh manis, soda, isotonik), total gula mendekati gula tambahan. Namun pada "
        "minuman berbasis susu atau sari buah, angka label merupakan gabungan gula alami (mis. laktosa) dan "
        "gula tambahan. Oleh karena itu, baik di layar Hasil Simulasi maupun sistem Tanya AI, aplikasi tidak "
        "mengklaim 100% angka label produk susu sebagai gula tambahan, melainkan menyertakan catatan pembeda netral.\n"
        "2. Out-of-Domain Guard (Makanan Padat): Makanan padat kemasan (seperti snack/kacang Sukro/biskuit) "
        "memiliki Takaran Saji bersatuan gram (g), bukan mililiter (mL). Parser backend mendeteksi satuan gram "
        "dan menampilkan peringatan sopan bahwa SadarGula dirancang khusus untuk minuman kemasan (mL).\n"
        "3. Larangan Klaim Kausalitas Medis: Sistem dilarang menyatakan satu botol minuman pasti menyebabkan "
        "penyakit tertentu atau aman bagi penderita kondisi medis tertentu."
    )

    # ===== BAB 2 =====
    _add_heading_1(doc, "2. Arsitektur Sistem, Privasi Foto, dan Isolasi Multi-Akun")
    _add_body(
        doc,
        "Alur pemrosesan data dari pemindaian hingga penyimpanan riwayat berjalan dalam arsitektur "
        "hibrida on-device dan API lokal agar responsif sekaligus menjaga privasi gambar pengguna:"
    )
    _add_bullet(
        doc,
        "Pipeline Scan (CV -> OCR -> Parser): ",
        "Foto kemasan (Kamera/Galeri) -> Orientasi EXIF otomatis -> Letterbox 640x640 -> "
        "Deteksi bounding box YOLO11n LiteRT on-device (4 thread CPU) -> Crop area dengan margin aman +10% -> "
        "Google ML Kit OCR on-device + Row-Aware Spatial Line Reconstruction -> "
        "FastAPI POST /parse-nutrition (Hybrid LLM + Regex fallback) -> ScanPreviewScreen (validasi human-in-the-loop) -> "
        "ResultScreen (Visualisasi Botol Fisika) -> Cloud Firestore."
    )
    _add_bullet(
        doc,
        "Kebijakan Privasi Foto (Zero Image Upload): ",
        "Foto label minuman tidak pernah diunggah ke backend FastAPI maupun Cloud Firestore. "
        "File foto kamera sementara dihapus otomatis setelah pengguna keluar dari ScanPreviewScreen, "
        "dan file potongan sementara hasil YOLO11n dihapus langsung di blok finally setelah ML Kit OCR selesai. "
        "Yang disimpan ke Firestore (DrinkSimulation.toMap()) murni snapshot teks dan angka."
    )
    _add_bullet(
        doc,
        "Isolasi Keamanan Antar Akun (2 Lapis): ",
        "(a) Lapis Klien Flutter: riwayat scan disimpan pada subkoleksi users/{uid}/scan_history, "
        "data dummy/loginDemo dihapus dari produksi, dan saat logout seluruh state riwayat scan, "
        "seleksi perbandingan, serta sesi chat Tanya AI dikosongkan. "
        "(b) Lapis Server Firebase: Firestore Security Rules (firestore.rules) telah dipublikasikan "
        "di Firebase Console (sadargula-58840) dengan aturan ketat request.auth != null && request.auth.uid == userId "
        "serta penolakan default (allow read, write: if false) untuk seluruh jalur lainnya."
    )

    # ===== BAB 3 =====
    _add_heading_1(doc, "3. Metodologi Computer Vision, Audit Data Leakage, & Hasil YOLO11n")

    _add_heading_2(doc, "3.1 Desain Kelas dan Sumber Dataset (Baseline v1)")
    _add_body(
        doc,
        "Model deteksi objek difokuskan pada 2 kelas sesuai kebutuhan ekstraksi label BPOM Indonesia: "
        "kelas 0: ingredients (blok daftar komposisi) dan kelas 1: nutrition_table (tabel Informasi Nilai Gizi). "
        "Dataset Baseline v1 terdiri dari 83 gambar teranotasi (101 kotak bounding box) dari 45 produk minuman "
        "unik Indonesia, yang berasal dari kombinasi foto primer kamera HP dan foto sekunder publik "
        "Open Food Facts Indonesia (prefix barcode GS1 899..., lisensi terbuka ODbL / CC-BY-SA, "
        "terdokumentasi lengkap di ml_training/raw_samples/sekunder_internet/sources_metadata.csv)."
    )

    _add_heading_2(doc, "3.2 Temuan Audit Data Leakage & Pembagian Dataset per Produk")
    _add_body(
        doc,
        "Salah satu temuan metodologi penting dalam proyek ini adalah audit pembagian dataset acak bawaan Roboflow. "
        "Skrip audit (ml_training/prepare_roboflow_split.py) menemukan bahwa pembagian acak per gambar membocorkan "
        "14 dari 45 produk unik (31%) ke lebih dari satu split (foto dari botol/produk yang sama muncul sekaligus di train dan test). "
        "Untuk menjamin evaluasi objektif, seluruh gambar dikelompokkan ulang berdasarkan ID produk/barcode dan "
        "dibagi secara deterministik (seed=42, rasio 70% train / 15% val / 15% test) sehingga 0% produk bocor antar split:"
    )
    _add_styled_table(
        doc,
        ["Split", "Produk Unik", "Jumlah Gambar", "Kotak ingredients (0)", "Kotak nutrition_table (1)", "Produk Bocor"],
        [
            ["Train", "31", "58", "33", "38", "0"],
            ["Validation (Val)", "7", "11", "4", "8", "0"],
            ["Test (Unseen Products)", "7", "14", "9", "9", "0"],
            ["Total", "45", "83", "46", "55", "0 (0%)"],
        ],
    )

    _add_heading_2(doc, "3.3 Konfigurasi Training & Evaluasi Objektif Test Set")
    _add_body(
        doc,
        "Pelatihan dilakukan menggunakan transfer learning dari bobot pretrained yolo11n.pt "
        "(101 layer, 2.597.294 parameter, 6,4 GFLOPs) pada Google Colab GPU Tesla T4 (14,9 GB VRAM) "
        "dengan Ultralytics 8.4.265: epochs=100, imgsz=640, batch=16, patience=20 (early stopping), seed=42, "
        "degrees=10.0, hsv_v=0.35. Augmentasi horizontal/vertical flip dimatikan secara eksplisit "
        "(fliplr=0.0, flipud=0.0) karena teks label kemasan tidak pernah muncul terbalik cermin di kamera nyata. "
        "Model terbaik diekspor ke format LiteRT FP32 (best.tflite -> assets/models/yolo11n_label.tflite, 10,2 MB)."
    )
    _add_styled_table(
        doc,
        ["Kelas Evaluasi (Test Set)", "Images", "Instances", "Precision (P)", "Recall (R)", "mAP@50", "mAP@50-95"],
        [
            ["0: ingredients", "8", "9", "34,3%", "22,2%", "24,7%", "11,4%"],
            ["1: nutrition_table", "8", "9", "89,8%", "98,4%", "97,7%", "39,4%"],
            ["Keseluruhan (all)", "14", "18", "62,1%", "60,3%", "61,2%", "25,4%"],
        ],
    )
    _add_body(
        doc,
        "Kecepatan inferensi pada GPU Tesla T4 tercatat 5,3 ms/gambar. Perbedaan performa yang tajam antara "
        "nutrition_table (mAP@50 = 97,7%, Recall = 98,4%) dan ingredients (mAP@50 = 24,7%) dijelaskan oleh "
        "karakteristik visual: tabel Informasi Nilai Gizi memiliki bingkai dan struktur kolom yang sangat seragam, "
        "sedangkan blok Komposisi berupa teks paragraf tanpa bingkai dengan tata letak yang sangat bervariasi "
        "serta jumlah sampel latih yang masih terbatas pada Baseline v1 (33 kotak train, 4 kotak val). "
        "Sebagai mitigasi rekayasa di aplikasi, sistem menerapkan margin crop +10% untuk tabel gizi serta "
        "fallback OCR gambar penuh bila kotak komposisi tidak terdeteksi."
    )

    # ===== BAB 4 =====
    _add_heading_1(doc, "4. Temuan Lapangan, Rekonstruksi OCR, Hybrid Parser, & Simulasi Fisika")
    _add_bullet(
        doc,
        "Temuan Teknis #1 — Layout Tensor NCHW pada LiteRT (Ultralytics 8.4): ",
        "Saat pengujian perdana di perangkat Android 13, runtime TFLite memunculkan galat "
        "input_channel % filter_input_channel != 0 (640 % 3 = 1) karena model hasil export format='litert' "
        "memakai urutan tensor NCHW [1, 3, 640, 640], bukan NHWC [1, 640, 640, 3]. "
        "LabelDetectorService diperbarui untuk mendeteksi bentuk input & output tensor secara dinamis "
        "dengan buffer Float32List dan 4 thread CPU."
    )
    _add_bullet(
        doc,
        "Temuan Teknis #2 — Tabel 2 Kolom ML Kit OCR & Rekonstruksi Baris Spasial: ",
        "Pengujian langsung pada kemasan Teh Kotak menunjukkan output mentah recognized.text pada ML Kit "
        "mengelompokkan kolom kiri (nama gizi) dan kolom kanan (angka nilai) menjadi dua blok vertikal terpisah "
        "sehingga parser regex gagal mencocokkan nilai gula, energi, dan natrium. Masalah ini diselesaikan dengan "
        "algoritma Row-Aware Spatial Line Reconstruction di OcrService berdasarkan koordinat boundingBox setiap TextLine "
        "(pengelompokan sumbu-Y dengan toleransi <= 65% tinggi huruf lalu pengurutan sumbu-X kiri-ke-kanan)."
    )
    _add_bullet(
        doc,
        "Hybrid Nutrition Parser (LLM Terstruktur + Fallback Regex): ",
        "Untuk menangani variasi penulisan label BPOM (mis. 'Takaran saji 1 pak (225 ml)', 'Garam(Natrium)/Salt(Sodium)', "
        "blok komposisi di atas tabel gizi, serta typo OCR seperti '330 m1' atau '159' untuk '15g'), "
        "backend FastAPI (/parse-nutrition) menggabungkan ekstraktor regex deterministik dengan ekstraktor JSON "
        "terstruktur berbasis gemini-3.5-flash-lite (hanya menerima teks OCR, dilarang mengarang angka, fallback otomatis ke regex saat offline)."
    )
    _add_bullet(
        doc,
        "Model Fisika Simulasi Botol (Deconstructed Visualization): ",
        "Massa tiap zat gizi (g/mg) dikonversi ke volume fisik (mL) melalui rumus V = m / rho menggunakan "
        "massa jenis curah nyata: gula pasir kering rho = 0,85 g/mL, garam dapur NaCl (konversi stoikiometri "
        "Na x 2,542) rho = 1,20 g/mL, dan lemak jenuh rho = 0,90 g/mL (mengapung di atas air). "
        "Lapisan mikro (< 1,5% skala botol) ditandai garis penunjuk (callout leader line) agar proporsi tidak menipu. "
        "Catatan metodologi: simulasi menggunakan pendekatan deconstructed ingredients (bahan dipisah sebelum larut "
        "dalam air) agar konsumen dapat melihat volume fisik gula secara konkret; air hanya ditampilkan dengan label "
        "'Estimasi' bila kata 'Air'/'Water' benar-benar tercantum di daftar komposisi."
    )

    # ===== BAB 5 =====
    _add_heading_1(doc, "5. Asisten Edukasi Tanya AI dengan Guardrail 2 Lapis (Defense-in-Depth)")
    _add_body(
        doc,
        "Modul Tanya AI (backend_api/app/chat_service.py) diaudit dan diperkuat dengan pendekatan "
        "pertahanan dua lapis serta validasi skema ketat di Pydantic (schemas.py):"
    )
    _add_bullet(
        doc,
        "Lapis 1 — Medical Guardrail Deterministik (Regex Batas Kata Utuh \\b): ",
        "Mendeteksi pertanyaan terkait diagnosis, obat, kehamilan, atau penyakit (diabetes, ginjal, hipertensi, maag, dll.) "
        "sebelum memanggil LLM. Penggunaan batas kata utuh (\\b) memperbaiki bug false positive pencocokan substring "
        "sehingga kata biasa seperti 'sobat' tidak lagi keliru terblokir oleh kata kunci 'obat'."
    )
    _add_bullet(
        doc,
        "Lapis 2 — System Prompt Ilmiah & Anti-Prompt Injection: ",
        "Mengintegrasikan profil AHA (termasuk penanganan eksplisit usia < 2 tahun agar tidak mencetak 'None g'), "
        "preferensi bahasa (ID/EN) dan satuan (gram/sdt), pembedaan total gula vs gula alami pada produk susu/sari buah, "
        "penolakan topik di luar gula minuman kemasan, serta pembungkus [PERTANYAAN PENGGUNA]...[/PERTANYAAN PENGGUNA] "
        "untuk memisahkan input pengguna dari instruksi sistem."
    )

    # ===== BAB 6 =====
    _add_heading_1(doc, "6. Hasil Pengujian Otomatis dan Uji Lapangan Perangkat Nyata")
    _add_styled_table(
        doc,
        ["Jenis Pengujian", "File / Perangkat", "Cakupan Uji", "Hasil"],
        [
            [
                "Unit Test Backend AI",
                "backend_api/tests/test_chat_service.py",
                "True positive medis, anti-false positive ('sobat'), validasi spasi kosong, AHA < 2 th, produk susu, bahasa EN, anti-prompt injection",
                "7 / 7 LULUS (OK)",
            ],
            [
                "Unit Test Backend Parser",
                "backend_api/tests/test_parser.py",
                "Label nyata Teh Pucuk, Frisian Flag (1 pak 225 ml), Kapal Api (komposisi di atas tabel), Aqua (0 g & typo OCR), Teh Kotak 2 kolom, Hybrid LLM, guard makanan padat (Sukro)",
                "7 / 7 LULUS (OK)",
            ],
            [
                "Unit Test Sinkronisasi Flutter",
                "test/history_sync_test.dart",
                "Muat riwayat per uid, simpan tanpa foto, hapus + rollback gagal jaringan, isolasi logout & chat antar akun",
                "4 / 4 LULUS (OK)",
            ],
            [
                "Analisis Statis Dart",
                "flutter analyze (seluruh file Phase 2–4)",
                "Pemeriksaan tipe, null-safety, dan kualitas kode",
                "0 Error, 0 Warning",
            ],
            [
                "Uji Perangkat Nyata #1",
                "Xiaomi Redmi 2201117TY (Android 13)",
                "Scan Botol Air Mineral 330 mL (YOLO11n conf=96%, OCR & FastAPI 200 OK)",
                "Berhasil (2,28 s @1-thread -> dioptimasi ke 4-thread)",
            ],
            [
                "Uji Perangkat Nyata #2",
                "Xiaomi Redmi 2201117TY (Android 13)",
                "Scan Teh Kotak 200 mL (YOLO11n conf=95%, Hybrid Parser -> 200 mL, Gula 15 g, Energi 60 kkal, Natrium 25 mg, Lemak Jenuh 0 g)",
                "100% Akurat pada seluruh metrik label",
            ],
        ],
    )

    # ===== BAB 7 =====
    _add_heading_1(doc, "7. Informasi & Checklist Wajib untuk Rekan Kelompok (Laporan & Jurnal)")
    _add_body(
        doc,
        "Bagian ini merangkum hal-hal wajib yang perlu dilampirkan dan diperhatikan oleh tim penulis "
        "laporan tugas besar maupun naskah jurnal agar isi tulisan 100% sinkron dengan implementasi nyata:"
    )
    _add_bullet(
        doc,
        "1. Lampirkan Grafik Eksperimen YOLO11n dari Colab: ",
        "Sertakan results.png (kurva Box/Cls/DFL Loss & mAP), confusion_matrix.png, dan val_batch0_pred.jpg "
        "pada Bab Hasil & Pembahasan. Tegaskan bahwa seluruh metrik akhir (mAP@50 = 61,2%, nutrition_table = 97,7%) "
        "diukur pada Test Set yang 0% bocor dari data latih."
    )
    _add_bullet(
        doc,
        "2. Sitasi Dataset Publik Secara Transparan: ",
        "Cantumkan bahwa dataset sekunder berasal dari Open Food Facts Indonesia (lisensi ODbL / CC-BY-SA) "
        "dan rujuk file sources_metadata.csv (44 produk barcode 899...) serta foto primer kamera HP."
    )
    _add_bullet(
        doc,
        "3. Bukti Keamanan & Privasi: ",
        "Ambil screenshot pengujian Rules Playground di Firebase Console (project sadargula-58840) "
        "yang menunjukkan akses uid sama = Allow dan lintas uid = Deny, serta cantumkan struktur "
        "dokumen scan_history tanpa field foto."
    )
    _add_bullet(
        doc,
        "4. Dokumentasi Antarmuka Phase 4: ",
        "Sertakan screenshot layar terbaru (Beranda pastel, Floating Pill Bottom Nav, Pindai Kamera, "
        "Hasil Pindai, Hasil Simulasi Botol PET ramping, Riwayat & Bandingkan, Wawasan & Tanya AI, dan Profil)."
    )
    _add_bullet(
        doc,
        "5. Rencana Pengembangan (Future Work / Saran Penelitian): ",
        "Tuliskan secara jujur keterbatasan Baseline v1 pada kelas ingredients (mAP@50 = 24,7%) dan "
        "rekomendasikan pengumpulan 150–250 foto primer tambahan (terutama blok Komposisi yang beragam) "
        "untuk melatih Model v2 guna membandingkan peningkatan Recall & mAP@50-95."
    )

    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(OUTPUT_PATH))
    return OUTPUT_PATH


if __name__ == "__main__":
    saved = build_document()
    print(f"Dokumen Word berhasil dibuat di: {saved}")
