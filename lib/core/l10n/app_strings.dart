import '../../models/user_profile.dart';

class AppStrings {
  final AppLanguage lang;

  const AppStrings(this.lang);

  bool get _id => lang == AppLanguage.id;

  // Navigasi bawah (5 tab)
  String get navHome => _id ? 'Beranda' : 'Home';
  String get navHistory => _id ? 'Riwayat' : 'History';
  String get navSimulate => _id ? 'Simulasikan' : 'Simulate';
  String get navInsight => _id ? 'Wawasan' : 'Insight';
  String get navProfile => _id ? 'Profile' : 'Profile';

  // Umum
  String get back => _id ? 'Kembali' : 'Back';
  String get cancel => _id ? 'Batal' : 'Cancel';
  String get save => _id ? 'Simpan' : 'Save';
  String get edit => 'Edit';
  String get delete => _id ? 'Hapus' : 'Delete';
  String get search => _id ? 'Cari nama minuman...' : 'Search drink name...';
  String get unitGram => 'GRAM';
  String get unitSdt => _id ? 'SDT' : 'TSP';

  // Beranda
  String greeting(String name) => _id ? 'Halo, $name' : 'Hi,$name';
  String get dailyLimitTitle =>
      _id ? 'Batas Gula Harian (AHA)' : 'Daily Sugar Limit (AHA)';
  String get avoidAddedSugar =>
      _id ? 'Hindari gula tambahan' : 'Avoid added sugars';
  String get editProfileData => _id ? 'Ubah data diri' : 'Edit personal info';
  String get homeEducationTitle =>
      _id ? 'Panduan Membaca Label' : 'Label Reading Guide';
  String get homeEducationSubtitle => _id
      ? 'Ketuk artikel untuk membaca penjelasan lengkap.'
      : 'Tap an article to read the full guide.';
  String get sourceLabel => _id ? 'Sumber' : 'Source';

  // Riwayat & Bandingkan
  String get tabHistoryList => _id ? 'Riwayat Simulasi' : 'Simulation History';
  String get tabCompare => _id ? 'Bandingkan' : 'Compare';
  String get emptyHistory =>
      _id ? 'Belum ada simulasi yang cocok.' : 'No matching simulations yet.';
  String get selectDrinkA => _id ? 'Minuman 1' : 'Drink 1';
  String get selectDrinkB => _id ? 'Minuman 2' : 'Drink 2';
  String get compareCompositionTitle =>
      _id ? 'Perbandingan Komposisi' : 'Composition Comparison';
  String get compareDiffLabel => _id ? 'Selisih' : 'Difference';
  String get servingLabel => _id ? 'Takaran saji' : 'Serving size';
  String get sugarLabel => _id ? 'Gula' : 'Sugar';
  String get energyLabel => _id ? 'Energi' : 'Energy';
  String get sodiumLabel => _id ? 'Natrium' : 'Sodium';
  String get satFatLabel => _id ? 'Lemak jenuh' : 'Saturated fat';
  String get ahaImpactLabel => _id ? 'Dampak batas AHA' : 'AHA limit impact';
  String get sharedScaleNote => _id
      ? 'Kedua botol memakai skala volume bersama agar tinggi isi sebanding.'
      : 'Both bottles share the same volume scale for fair visual comparison.';

  // Pindai & Simulasi
  String get scanTitle => _id ? 'PINDAI KOMPOSISI' : 'SCAN COMPOSITION';
  String get drinkNameLabel => _id ? 'Nama minuman' : 'Drink name';
  String get drinkNameHint =>
      _id ? 'Contoh: Susu Cokelat UHT' : 'Example: Chocolate UHT Milk';
  String get scanFrameHint => _id
      ? 'Arahkan kotak ke label nilai gizi & komposisi'
      : 'Align frame with nutrition facts & ingredients';
  String get btnCamera => _id ? 'Kamera' : 'Camera';
  String get btnGallery => _id ? 'Galeri' : 'Gallery';
  String get btnManualInput => _id ? 'Input Manual' : 'Manual Input';
  String get btnSimulate => _id ? 'Simulasikan' : 'Simulate';
  String get previewTitle => _id ? 'Hasil Pindai' : 'Scan Result';
  String get editCompositionTitle =>
      _id ? 'Edit Komposisi' : 'Edit Composition';
  String get ingredientsLabel => _id ? 'Daftar komposisi' : 'Ingredients';
  String get addIngredientHint =>
      _id ? 'Tambah bahan (opsional)' : 'Add ingredient (optional)';
  String get noPhotoStoredNote => _id
      ? 'Foto tidak disimpan; hanya data teks dan angka komposisi yang tercatat.'
      : 'Photos are not stored; only text and numeric composition data are saved.';

  // Hasil Simulasi (urutan: Jalan Santai → Deskripsi → Saran)
  String get resultTitle => _id ? 'Hasil Simulasi' : 'Simulation Result';
  String get walkSectionTitle =>
      _id ? 'Estimasi Jalan Santai' : 'Casual Walk Estimate';
  String get descriptionSectionTitle => _id ? 'Deskripsi' : 'Description';
  String get adviceSectionTitle => _id ? 'Saran' : 'Notes & Advice';
  String get noWaterNote => _id
      ? 'Tidak tercantum air tambahan pada daftar komposisi.'
      : 'No added water listed in the ingredients.';
  String get energyFootnote => _id
      ? 'Energi (kkal) bukan zat berwujud sehingga tidak digambarkan sebagai lapisan.'
      : 'Energy (kcal) is not a physical substance so it is shown as text only.';
  String get measuredTag => _id ? 'Terukur' : 'Measured';
  String get estimatedTag => _id ? 'Estimasi' : 'Estimated';

  // Insight (Materi | Tanya AI)
  String get tabArticles => _id ? 'Materi' : 'Articles';
  String get tabAskAi => _id ? 'Tanya AI' : 'Ask AI';
  String aiGreeting(String name) => _id ? 'Halo, $name' : 'Hello,$name';
  String get aiHint =>
      _id ? 'Tanyakan soal gula atau label...' : 'Ask about sugar or labels...';
  String get aiHistoryTitle =>
      _id ? 'Riwayat Chat (30 hari)' : 'Chat History (30 days)';
  String get aiNewChat => _id ? 'Chat Baru' : 'New Chat';
  String get aiEmptyHistory =>
      _id ? 'Belum ada riwayat pertanyaan.' : 'No chat history yet.';
  String get aiDisclaimer => _id
      ? 'Informasi edukasi umum, bukan diagnosis atau pengganti saran medis.'
      : 'General educational info only, not medical advice or diagnosis.';

  // Profile
  String get sectionAccount => _id ? 'Akun' : 'Account';
  String get sectionSystem => _id ? 'Sistem' : 'System';
  String get menuPersonalData => _id ? 'Data Diri' : 'Personal Info';
  String get menuChangePassword => _id ? 'Ubah Kata Sandi' : 'Change Password';
  String get menuVerifyEmail => _id ? 'Verifikasi Email' : 'Verify Email';
  String get verified => _id ? 'Terverifikasi' : 'Verified';
  String get unverified => _id ? 'Belum verifikasi' : 'Unverified';
  String get menuLanguage => _id ? 'Bahasa' : 'Language';
  String get menuUnit => _id ? 'Satuan Takar' : 'Sugar Unit';
  String get logout => _id ? 'Keluar' : 'Log Out';
  String get nameField => _id ? 'Nama' : 'Name';
  String get birthDateField => _id ? 'Tanggal lahir' : 'Birth date';
  String get genderField => _id ? 'Jenis kelamin' : 'Gender';
  String get male => _id ? 'Pria' : 'Male';
  String get female => _id ? 'Wanita' : 'Female';
  String get weightField => _id ? 'Berat badan (kg)' : 'Weight (kg)';
}
