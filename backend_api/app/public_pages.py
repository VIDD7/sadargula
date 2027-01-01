from typing import Optional


def _format_mb_id(size_mb: float) -> str:
    return f"{size_mb:.1f}".replace(".", ",")


def render_home_page(
    *,
    apk_available: bool = False,
    apk_size_mb: Optional[float] = None,
    app_version: str = "1.0",
    apk_cache_key: Optional[str] = None,
) -> str:
    """Halaman beranda & unduh APK Sadar Gula (selaras tema solid #0F5247)."""
    if apk_available:
        size_note = (
            f" · {_format_mb_id(apk_size_mb)} MB"
            if apk_size_mb is not None and apk_size_mb > 0
            else ""
        )
        download_href = (
            f"/download/sadargula.apk?v={apk_cache_key}"
            if apk_cache_key
            else "/download/sadargula.apk"
        )
        download_block = f"""
      <div class="actions">
        <a class="btn btn-primary" href="{download_href}" download="SadarGula-v{app_version}.apk">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/>
            <polyline points="7 10 12 15 17 10"/>
            <line x1="12" y1="15" x2="12" y2="3"/>
          </svg>
          Unduh APK Android (v{app_version})
        </a>
        <a class="btn btn-outline" href="/privacy">Kebijakan Privasi</a>
      </div>
      <p class="meta">Android 7.0+ · Gratis{size_note}</p>
"""
    else:
        download_block = """
      <div class="actions">
        <a class="btn btn-outline" href="/privacy">Kebijakan Privasi</a>
      </div>
      <p class="meta">Paket APK Android sedang disiapkan dan akan segera tersedia di halaman ini.</p>
"""

    return f"""<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Sadar Gula — Pindai Labelnya, Lihat Isi Sebenarnya!</title>
  <meta name="description" content="Unduh aplikasi Android Sadar Gula untuk memindai label gizi minuman kemasan, menyimulasikan kandungan gula dalam botol, dan mengecek batas harian AHA." />
  <link rel="icon" type="image/png" href="/assets/logo.png" />
  <style>
    :root {{
      --primary: #0F5247;
      --primary-hover: #0B3E36;
      --primary-soft: #E6F0EE;
      --bg: #F4F6F8;
      --surface: #FFFFFF;
      --ink: #111827;
      --muted: #64748B;
      --border: #E2E8F0;
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Plus Jakarta Sans", Helvetica, Arial, sans-serif;
      background: var(--bg);
      color: var(--ink);
      line-height: 1.6;
      -webkit-font-smoothing: antialiased;
    }}
    .wrap {{
      max-width: 760px;
      margin: 0 auto;
      padding: 36px 18px 56px;
    }}
    .card {{
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 22px;
      padding: 28px;
      margin-bottom: 16px;
    }}
    .hero-head {{
      display: flex;
      align-items: center;
      gap: 16px;
      margin-bottom: 16px;
    }}
    .logo {{
      width: 60px;
      height: 60px;
      border-radius: 16px;
      display: block;
      flex-shrink: 0;
    }}
    .brand-name {{
      margin: 0;
      font-size: 26px;
      line-height: 1.15;
      letter-spacing: -0.4px;
      font-weight: 800;
      color: var(--ink);
    }}
    .tagline {{
      margin: 3px 0 0;
      font-size: 14px;
      font-weight: 600;
      color: var(--primary);
    }}
    .lead {{
      margin: 0 0 20px;
      color: var(--muted);
      font-size: 15px;
    }}
    .actions {{
      display: flex;
      flex-wrap: wrap;
      gap: 10px;
      align-items: center;
    }}
    .btn {{
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      text-decoration: none;
      font-size: 14.5px;
      font-weight: 600;
      padding: 13px 22px;
      border-radius: 999px;
      transition: background 0.15s ease, border-color 0.15s ease;
    }}
    .btn-primary {{
      background: var(--primary);
      color: #FFFFFF;
    }}
    .btn-primary:hover {{
      background: var(--primary-hover);
    }}
    .btn-outline {{
      background: var(--surface);
      color: var(--ink);
      border: 1px solid var(--border);
    }}
    .btn-outline:hover {{
      border-color: var(--primary);
      color: var(--primary);
    }}
    .meta {{
      margin: 12px 0 0;
      font-size: 12.5px;
      color: var(--muted);
    }}
    h2 {{
      margin: 0 0 14px;
      font-size: 17px;
      font-weight: 700;
      letter-spacing: -0.2px;
      color: var(--ink);
    }}
    .steps {{
      list-style: none;
      margin: 0;
      padding: 0;
      display: grid;
      gap: 12px;
    }}
    .steps li {{
      display: flex;
      align-items: flex-start;
      gap: 12px;
      font-size: 14px;
      color: var(--muted);
    }}
    .step-num {{
      width: 26px;
      height: 26px;
      border-radius: 999px;
      background: var(--primary);
      color: #FFFFFF;
      font-size: 12.5px;
      font-weight: 700;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      flex-shrink: 0;
      margin-top: 1px;
    }}
    .steps strong {{
      color: var(--ink);
    }}
    .grid {{
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 12px;
    }}
    .feature {{
      background: var(--bg);
      border: 1px solid var(--border);
      border-radius: 16px;
      padding: 15px;
    }}
    .feature h3 {{
      margin: 0 0 5px;
      font-size: 14.5px;
      font-weight: 700;
      color: var(--ink);
    }}
    .feature p {{
      margin: 0;
      font-size: 13px;
      color: var(--muted);
      line-height: 1.5;
    }}
    .privacy-note {{
      margin-top: 14px;
      padding: 14px 16px;
      background: var(--primary-soft);
      border: 1px solid rgba(15, 82, 71, 0.18);
      border-radius: 16px;
      font-size: 13px;
      color: var(--ink);
    }}
    .contact-card {{
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 16px;
      flex-wrap: wrap;
    }}
    .contact-card p {{
      margin: 4px 0 0;
      font-size: 13.5px;
      color: var(--muted);
    }}
    footer {{
      text-align: center;
      font-size: 12.5px;
      color: var(--muted);
      margin-top: 22px;
    }}
    footer a {{
      color: var(--primary);
      text-decoration: none;
      font-weight: 600;
    }}
    @media (max-width: 560px) {{
      .card {{ padding: 22px 18px; }}
      .grid {{ grid-template-columns: 1fr; }}
      .btn {{ width: 100%; }}
    }}
  </style>
</head>
<body>
  <main class="wrap">
    <section class="card">
      <div class="hero-head">
        <img class="logo" src="/assets/logo.png" alt="Logo Sadar Gula" width="60" height="60" />
        <div>
          <h1 class="brand-name">Sadar Gula</h1>
          <p class="tagline">Pindai Labelnya, Lihat Isi Sebenarnya!</p>
        </div>
      </div>
      <p class="lead">
        Pindai label informasi nilai gizi minuman kemasan, lihat simulasi visual kandungan gula di dalam botol,
        dan bandingkan dengan batas konsumsi gula harian berdasarkan pedoman AHA.
      </p>
      {download_block}
    </section>

    <section class="card">
      <h2>Cara Pasang di HP Android</h2>
      <ol class="steps">
        <li>
          <span class="step-num">1</span>
          <span>Ketuk tombol <strong>Unduh APK Android</strong> di atas hingga file selesai terunduh.</span>
        </li>
        <li>
          <span class="step-num">2</span>
          <span>Buka file <strong>SadarGula-v{app_version}.apk</strong> dari notifikasi atau folder <em>Download</em>. Jika Android meminta izin, aktifkan <strong>Izinkan dari sumber ini</strong> lalu ketuk <strong>Install</strong>.</span>
        </li>
        <li>
          <span class="step-num">3</span>
          <span>Buka aplikasi <strong>Sadar Gula</strong>, masuk dengan Akun Google atau Email, lalu lengkapi profil singkat untuk menghitung batas gula harianmu.</span>
        </li>
      </ol>
    </section>

    <section class="card">
      <h2>Fitur Utama</h2>
      <div class="grid">
        <div class="feature">
          <h3>Pindai Label Gizi</h3>
          <p>Arahkan kamera ke tabel nilai gizi dan komposisi kemasan minuman, atau pilih foto dari galeri.</p>
        </div>
        <div class="feature">
          <h3>Simulasi Visual Botol</h3>
          <p>Lihat proporsi gula, air, lemak jenuh, dan natrium secara visual beserta persentase batas harian AHA.</p>
        </div>
        <div class="feature">
          <h3>Bandingkan 2 Minuman</h3>
          <p>Bandingkan dua minuman kemasan berdampingan dengan skala takaran saji yang setara.</p>
        </div>
        <div class="feature">
          <h3>Materi &amp; Tanya AI</h3>
          <p>Pelajari cara membaca label gizi, pemanis tersembunyi, dan tanyakan seputar minuman yang baru dipindai.</p>
        </div>
      </div>
      <div class="privacy-note">
        <strong>Privasi terjaga:</strong> foto kemasan yang kamu pindai tidak disimpan di server. Hanya data teks dan angka kandungan gizi yang tersimpan di riwayat akunmu.
      </div>
    </section>

    <section class="card contact-card">
      <div>
        <h2 style="margin-bottom:0;">Kontak</h2>
        <p>Ada kendala pemasangan, masukan, atau pertanyaan seputar aplikasi?</p>
      </div>
      <a class="btn btn-primary" href="mailto:davidguntoro848@gmail.com?subject=Sadar%20Gula">Kontak Pengembang</a>
    </section>

    <footer>
      Sadar Gula &middot; <a href="/privacy">Kebijakan Privasi (Privacy Policy)</a>
    </footer>
  </main>
</body>
</html>
"""


def render_privacy_policy_page() -> str:
    """Halaman Kebijakan Privasi resmi Sadar Gula untuk kepatuhan Google OAuth & pengguna."""
    return """<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Kebijakan Privasi — Sadar Gula</title>
  <link rel="icon" type="image/png" href="/assets/logo.png" />
  <style>
    :root {
      --primary: #0F5247;
      --primary-hover: #0B3E36;
      --bg: #F4F6F8;
      --surface: #FFFFFF;
      --ink: #111827;
      --muted: #475569;
      --border: #E2E8F0;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Plus Jakarta Sans", Helvetica, Arial, sans-serif;
      background: var(--bg);
      color: var(--ink);
      line-height: 1.65;
    }
    .wrap {
      max-width: 720px;
      margin: 0 auto;
      padding: 36px 20px 56px;
    }
    .card {
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 22px;
      padding: 28px;
    }
    .top-bar {
      display: flex;
      align-items: center;
      gap: 14px;
      margin-bottom: 6px;
    }
    .back-btn {
      width: 40px;
      height: 40px;
      border-radius: 999px;
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--ink);
      display: inline-flex;
      align-items: center;
      justify-content: center;
      text-decoration: none;
      flex-shrink: 0;
      transition: border-color 0.15s ease, color 0.15s ease;
    }
    .back-btn:hover {
      border-color: var(--primary);
      color: var(--primary);
    }
    h1 {
      margin: 0;
      font-size: 23px;
      letter-spacing: -0.3px;
      line-height: 1.25;
    }
    .updated {
      margin: 6px 0 22px;
      font-size: 13px;
      color: #64748B;
    }
    h2 {
      margin: 22px 0 8px;
      font-size: 16px;
      color: var(--primary);
    }
    p, li {
      font-size: 14.5px;
      color: var(--muted);
    }
    ul {
      margin: 6px 0 0;
      padding-left: 18px;
    }
    li { margin-bottom: 6px; }
    .btn-contact {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      margin-top: 10px;
      padding: 11px 20px;
      border-radius: 999px;
      background: var(--primary);
      color: #FFFFFF;
      text-decoration: none;
      font-size: 14px;
      font-weight: 600;
      transition: background 0.15s ease;
    }
    .btn-contact:hover {
      background: var(--primary-hover);
    }
  </style>
</head>
<body>
  <main class="wrap">
    <article class="card">
      <div class="top-bar">
        <a class="back-btn" href="/" aria-label="Kembali">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <line x1="19" y1="12" x2="5" y2="12"/>
            <polyline points="12 19 5 12 12 5"/>
          </svg>
        </a>
        <h1>Kebijakan Privasi Sadar Gula</h1>
      </div>
      <p class="updated">Terakhir diperbarui: Desember 2026 &middot; Privacy Policy</p>

      <p>
        Kebijakan Privasi ini menjelaskan bagaimana aplikasi <strong>Sadar Gula</strong> mengumpulkan,
        menggunakan, dan melindungi informasi pengguna saat memakai aplikasi Android Sadar Gula.
      </p>

      <h2>1. Data yang Kami Kumpulkan</h2>
      <ul>
        <li><strong>Informasi Akun</strong>: nama, alamat email, dan foto profil (jika masuk menggunakan Akun Google atau mengunggah foto profil).</li>
        <li><strong>Profil Nutrisi</strong>: tanggal lahir, jenis kelamin, dan berat badan (opsional) yang digunakan semata-mata untuk menghitung batas konsumsi gula harian berdasarkan pedoman American Heart Association (AHA) serta estimasi aktivitas berjalan santai.</li>
        <li><strong>Riwayat Simulasi Minuman</strong>: data teks dan angka kandungan gizi (nama minuman, takaran saji, gula, energi, natrium, lemak jenuh, dan daftar komposisi) yang disimpan ke akun pengguna.</li>
      </ul>

      <h2>2. Privasi Foto &amp; Kamera</h2>
      <p>
        Foto kemasan minuman yang diambil melalui kamera atau dipilih dari galeri hanya diproses sementara
        untuk membaca teks label nilai gizi dan komposisi. <strong>Sadar Gula tidak menyimpan foto kemasan
        pengguna di server maupun cloud</strong>; hanya data teks dan angka komposisi yang disimpan ke riwayat.
      </p>

      <h2>3. Penggunaan Data &amp; Layanan Pihak Ketiga</h2>
      <ul>
        <li><strong>Google Sign-In &amp; Firebase Authentication</strong>: digunakan untuk autentikasi akun yang aman.</li>
        <li><strong>Cloud Firestore</strong>: digunakan untuk menyimpan profil pengguna dan riwayat simulasi secara terpisah per akun.</li>
        <li><strong>Layanan Pemrosesan Teks &amp; Tanya AI</strong>: teks label gizi dan pertanyaan chat diproses untuk menyajikan simulasi serta informasi edukasi umum (bukan diagnosis atau saran medis).</li>
        <li>Kami tidak menjual atau membagikan data pribadi pengguna kepada pihak ketiga untuk keperluan iklan.</li>
      </ul>

      <h2>4. Kontrol &amp; Penghapusan Data</h2>
      <p>
        Pengguna dapat memperbarui profil, menghapus riwayat simulasi, atau menghapus akun secara
        permanen langsung dari dalam aplikasi melalui menu <strong>Profil &rarr; Hapus Akun</strong>
        (seluruh data profil, riwayat pindai, dan riwayat chat akan ikut dihapus). Jika mengalami
        kendala, kamu juga dapat menghubungi pengembang melalui tombol kontak di bawah.
      </p>

      <h2>5. Kontak</h2>
      <p>
        Jika memiliki pertanyaan mengenai Kebijakan Privasi ini atau ingin mengajukan penghapusan akun,
        silakan hubungi tim pengembang Sadar Gula.
      </p>
      <a class="btn-contact" href="mailto:davidguntoro848@gmail.com?subject=Privasi%20Sadar%20Gula">Kontak Pengembang</a>
    </article>
  </main>
</body>
</html>
"""
