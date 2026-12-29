def render_home_page() -> str:
    """Halaman beranda publik Sadar Gula untuk verifikasi branding & informasi aplikasi."""
    return """<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Sadar Gula — Lihat Jelas, Minum Bijak</title>
  <meta name="description" content="Sadar Gula membantu membaca label informasi nilai gizi minuman kemasan, menyimulasikan kandungan gula secara visual, dan membandingkannya dengan batas harian AHA." />
  <style>
    :root {
      --primary: #0F5247;
      --primary-soft: #E6F0EE;
      --bg: #F4F6F8;
      --surface: #FFFFFF;
      --ink: #111827;
      --muted: #64748B;
      --border: #E2E8F0;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Plus Jakarta Sans", Helvetica, Arial, sans-serif;
      background: var(--bg);
      color: var(--ink);
      line-height: 1.6;
    }
    .wrap {
      max-width: 720px;
      margin: 0 auto;
      padding: 40px 20px 56px;
    }
    .card {
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 22px;
      padding: 28px;
      margin-bottom: 16px;
    }
    .brand {
      display: inline-block;
      font-size: 13px;
      font-weight: 700;
      letter-spacing: 0.2px;
      color: #FFFFFF;
      background: var(--primary);
      padding: 5px 12px;
      border-radius: 999px;
      margin-bottom: 14px;
    }
    h1 {
      margin: 0 0 10px;
      font-size: 28px;
      line-height: 1.25;
      letter-spacing: -0.4px;
    }
    h2 {
      margin: 0 0 10px;
      font-size: 17px;
      color: var(--ink);
    }
    p {
      margin: 0 0 14px;
      color: var(--muted);
      font-size: 15px;
    }
    ul {
      margin: 0;
      padding-left: 18px;
      color: var(--ink);
      font-size: 14.5px;
    }
    li { margin-bottom: 8px; }
    .actions {
      display: flex;
      flex-wrap: wrap;
      gap: 10px;
      margin-top: 20px;
    }
    .btn {
      display: inline-block;
      text-decoration: none;
      font-size: 14px;
      font-weight: 600;
      padding: 11px 20px;
      border-radius: 999px;
    }
    .btn-primary {
      background: var(--primary);
      color: #FFFFFF;
    }
    .btn-outline {
      background: var(--surface);
      color: var(--ink);
      border: 1px solid var(--border);
    }
    footer {
      text-align: center;
      font-size: 12.5px;
      color: var(--muted);
      margin-top: 24px;
    }
    footer a {
      color: var(--primary);
      text-decoration: none;
      font-weight: 600;
    }
  </style>
</head>
<body>
  <main class="wrap">
    <section class="card">
      <span class="brand">Sadar Gula</span>
      <h1>Lihat Jelas, Minum Bijak.</h1>
      <p>
        <strong>Sadar Gula</strong> adalah aplikasi edukasi nutrisi minuman kemasan berbasis Android
        yang membantu pengguna membaca label informasi nilai gizi secara lebih cepat dan mudah dipahami.
      </p>
      <div class="actions">
        <a class="btn btn-primary" href="/privacy">Kebijakan Privasi</a>
        <a class="btn btn-outline" href="mailto:davidguntoro848@gmail.com">Hubungi Pengembang</a>
      </div>
    </section>

    <section class="card">
      <h2>Fitur Utama</h2>
      <ul>
        <li><strong>Pindai Label Gizi</strong>: membaca takaran saji, gula, energi, natrium, lemak jenuh, dan komposisi dari kemasan minuman.</li>
        <li><strong>Simulasi Visual Botol</strong>: menampilkan proporsi kandungan minuman secara visual serta persentase terhadap batas harian AHA.</li>
        <li><strong>Bandingkan Minuman</strong>: membandingkan dua minuman berdampingan dengan skala volume yang setara.</li>
        <li><strong>Materi &amp; Tanya AI</strong>: edukasi umum mengenai label gizi, pemanis tersembunyi, dan batas gula harian.</li>
      </ul>
    </section>

    <footer>
      Sadar Gula &middot; <a href="/privacy">Kebijakan Privasi (Privacy Policy)</a> &middot;
      <a href="mailto:davidguntoro848@gmail.com">davidguntoro848@gmail.com</a>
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
  <style>
    :root {
      --primary: #0F5247;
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
    .back {
      display: inline-block;
      margin-bottom: 14px;
      color: var(--primary);
      text-decoration: none;
      font-size: 13.5px;
      font-weight: 600;
    }
    h1 {
      margin: 0 0 6px;
      font-size: 24px;
      letter-spacing: -0.3px;
    }
    .updated {
      margin: 0 0 22px;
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
    a { color: var(--primary); }
  </style>
</head>
<body>
  <main class="wrap">
    <article class="card">
      <a class="back" href="/">&larr; Kembali ke Beranda Sadar Gula</a>
      <h1>Kebijakan Privasi Sadar Gula</h1>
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
        Pengguna dapat memperbarui profil atau menghapus riwayat simulasi kapan saja langsung dari dalam
        aplikasi. Untuk permintaan penghapusan akun beserta seluruh data terkait, silakan kirim email ke
        <a href="mailto:davidguntoro848@gmail.com">davidguntoro848@gmail.com</a>.
      </p>

      <h2>5. Kontak</h2>
      <p>
        Jika memiliki pertanyaan mengenai Kebijakan Privasi ini, hubungi pengembang Sadar Gula di
        <a href="mailto:davidguntoro848@gmail.com">davidguntoro848@gmail.com</a>.
      </p>
    </article>
  </main>
</body>
</html>
"""
