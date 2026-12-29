import '../models/bottle_layer.dart';
import '../models/chat_models.dart';
import '../models/drink_simulation.dart';
import '../models/insight_article.dart';
import '../models/user_profile.dart';

class MockData {
  MockData._();

  static UserProfile initialUser() => UserProfile(
    uid: 'demo-user-01',
    name: 'Raka',
    email: 'raka@example.com',
    emailVerified: false,
    birthDate: DateTime(2005, 5, 12), // 19+ pria -> AHA ~36 g/hari
    gender: Gender.male,
    weightKg: 62.0,
    language: AppLanguage.id,
    unitDisplay: SugarUnit.gram,
  );

  static List<DrinkSimulation> sampleHistory() {
    final now = DateTime.now();
    return [
      DrinkSimulation(
        id: 'sim-01',
        name: 'Susu Cokelat UHT',
        servingSizeMl: 250,
        sugarG: 20,
        energyKcal: 170,
        sodiumMg: 100,
        satFatG: 3.5,
        ingredients: const [
          'Susu Sapi Segar',
          'Air',
          'Gula',
          'Bubuk Kakao (2%)',
          'Penstabil Nabati',
        ],
        explicitIngredients: const [
          ExplicitIngredient(name: 'Bubuk Kakao', pct: 2.0),
        ],
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      DrinkSimulation(
        id: 'sim-02',
        name: 'Teh Melati Botol',
        servingSizeMl: 350,
        sugarG: 24,
        energyKcal: 100,
        sodiumMg: 15,
        satFatG: 0,
        ingredients: const ['Air', 'Gula', 'Ekstrak Teh Melati (0,5%)'],
        explicitIngredients: const [
          ExplicitIngredient(name: 'Ekstrak Teh Melati', pct: 0.5),
        ],
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      DrinkSimulation(
        id: 'sim-03',
        name: 'Susu Plain UHT',
        servingSizeMl: 200,
        sugarG: 9,
        energyKcal: 130,
        sodiumMg: 90,
        satFatG: 4.0,
        ingredients: const ['Susu Sapi Segar'],
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      DrinkSimulation(
        id: 'sim-04',
        name: 'Minuman Isotonik',
        servingSizeMl: 350,
        sugarG: 21,
        energyKcal: 85,
        sodiumMg: 165,
        satFatG: 0,
        ingredients: const [
          'Air',
          'Gula',
          'Pengatur Keasaman',
          'Natrium Klorida',
        ],
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      DrinkSimulation(
        id: 'sim-05',
        name: 'Kopi Susu Botol',
        servingSizeMl: 240,
        sugarG: 18,
        energyKcal: 150,
        sodiumMg: 85,
        satFatG: 2.5,
        ingredients: const ['Air', 'Susu Bubuk', 'Gula', 'Ekstrak Kopi (1,2%)'],
        explicitIngredients: const [
          ExplicitIngredient(name: 'Ekstrak Kopi', pct: 1.2),
        ],
        createdAt: now.subtract(const Duration(days: 4)),
      ),
    ];
  }

  static List<InsightArticle> sampleArticles() => const [
    InsightArticle(
      id: 'art-aha',
      categoryId: 'Panduan Dasar',
      categoryEn: 'Basics',
      titleId: 'Batas Gula Harian Menurut AHA',
      titleEn: 'Daily Added Sugar Limits (AHA)',
      summaryId:
          'Ringkasan batas gula tambahan per kelompok usia dan jenis kelamin.',
      summaryEn: 'Overview of added sugar limits by age group and sex.',
      bodyId:
          'American Heart Association (AHA) menyarankan batas gula tambahan harian berdasarkan usia dan jenis kelamin:\n\n'
          '• Usia di bawah 2 tahun: hindari gula tambahan.\n'
          '• Usia 2–18 tahun: maksimal sekitar ~25 g per hari (~6 sendok teh).\n'
          '• Pria dewasa (19+ tahun): maksimal sekitar ~36 g per hari (~9 sendok teh).\n'
          '• Wanita dewasa (19+ tahun): maksimal sekitar ~25 g per hari (~6 sendok teh).\n\n'
          'Satu botol minuman manis dapat menyumbang lebih dari separuh batas harian dalam sekali minum.',
      bodyEn:
          'The American Heart Association (AHA) recommends daily added sugar limits by age and sex:\n\n'
          '• Under 2 years: avoid added sugars.\n'
          '• Ages 2–18: max ~25 g per day (~6 teaspoons).\n'
          '• Adult males (19+): max ~36 g per day (~9 teaspoons).\n'
          '• Adult females (19+): max ~25 g per day (~6 teaspoons).\n\n'
          'A single bottled sweet drink can easily account for more than half of a daily limit.',
      sourceName: 'AHA Scientific Statements (Circulation, 2009 & 2017)',
    ),
    InsightArticle(
      id: 'art-ingredients',
      categoryId: 'Baca Label',
      categoryEn: 'Label Reading',
      titleId: 'Cara Membaca Urutan Komposisi',
      titleEn: 'How to Read Ingredient Order',
      summaryId:
          'Bahan paling atas pada daftar komposisi memiliki proporsi terbesar.',
      summaryEn: 'The first items in an ingredient list represent the largest amounts.',
      bodyId:
          'Produsen mengurutkan daftar komposisi dari berat bahan paling besar ke paling kecil.\n\n'
          '• Jika "Gula" berada di urutan ke-1 atau ke-2, artinya gula merupakan salah satu penyusun utama produk.\n'
          '• Cek juga jumlah sajian per kemasan: angka di tabel nilai gizi bisa saja hanya berlaku untuk 1 sajian, bukan seluruh botol.\n'
          '• Sadar Gula selalu menampilkan simulasi sesuai takaran sajian yang tertulis pada label.',
      bodyEn:
          'Ingredients are listed in descending order by weight from largest to smallest.\n\n'
          '• If "Sugar" appears 1st or 2nd, it is one of the main components of the drink.\n'
          '• Always check servings per pack: nutrition facts may apply to one serving rather than the entire bottle.\n'
          '• Sadar Gula renders layers based on the serving size printed on the label.',
      sourceName: 'Panduan Umum Literasi Label Pangan',
    ),
    InsightArticle(
      id: 'art-names',
      categoryId: 'Komposisi',
      categoryEn: 'Ingredients',
      titleId: 'Nama Lain Gula di Kemasan',
      titleEn: 'Other Names for Sugar on Labels',
      summaryId: 'Kenali bentuk gula lain seperti sirup glukosa, fruktosa, dan maltodekstrin.',
      summaryEn: 'Spot alternate sugar names like glucose syrup, fructose, and maltodextrin.',
      bodyId:
          'Pada minuman kemasan, gula tidak selalu ditulis dengan kata "Gula". Beberapa istilah lain yang umum muncul antara lain:\n\n'
          '• Sukrosa, glukosa, dan fruktosa.\n'
          '• Sirup glukosa / sirup jagung tinggi fruktosa (HFCS).\n'
          '• Maltodekstrin dan dekstrosa.\n\n'
          'Membaca keseluruhan daftar komposisi membantu mengenali sumber rasa manis sebelum memilih minuman.',
      bodyEn:
          'Sugar does not always appear strictly as "Sugar". Common alternative names include:\n\n'
          '• Sucrose, glucose, and fructose.\n'
          '• Glucose syrup / high-fructose corn syrup (HFCS).\n'
          '• Maltodextrin and dextrose.\n\n'
          'Scanning the full ingredient list helps identify all sources of sweetness before choosing a drink.',
      sourceName: 'AHA Nutrition Guidance',
    ),
    InsightArticle(
      id: 'art-total-vs-added',
      categoryId: 'Catatan Data',
      categoryEn: 'Data Note',
      titleId: 'Total Gula vs. Gula Tambahan',
      titleEn: 'Total Sugar vs. Added Sugar',
      summaryId: 'Alasan label susu kemasan tetap mencatat gram gula meski tanpa gula pasir.',
      summaryEn: 'Why plain milk labels still report grams of sugar without added cane sugar.',
      bodyId:
          'Pedoman AHA secara spesifik membatasi gula tambahan (added sugars), yaitu gula yang ditambahkan selama proses pengolahan.\n\n'
          'Sementara itu, banyak label nilai gizi minuman di Indonesia hanya mencantumkan angka "Gula" sebagai total gula—sudah termasuk gula alami seperti laktosa pada susu. Memahami perbedaan ini membantu membaca hasil simulasi secara lebih objektif.',
      bodyEn:
          'AHA guidelines specifically focus on added sugars introduced during processing.\n\n'
          'Many beverage labels in Indonesia list a single "Sugar" line representing total sugar—which includes natural sugars like lactose in milk. Knowing this distinction keeps comparisons accurate and fair.',
      sourceName: 'AHA Scientific Statements (Circulation, 2009 & 2017)',
    ),
  ];

  static List<ChatSession> sampleChats() {
    final now = DateTime.now();
    return [
      ChatSession(
        id: 'chat-01',
        title: 'Beda gula di susu cokelat & plain',
        createdAt: now.subtract(const Duration(hours: 5)),
        updatedAt: now.subtract(const Duration(hours: 5)),
        drinkContextName: 'Susu Cokelat UHT',
        messages: [
          ChatMessage(
            id: 'm1',
            role: ChatRole.user,
            text: 'Kenapa susu plain tetap ada gula 9 g?',
            createdAt: now.subtract(const Duration(hours: 5)),
          ),
          ChatMessage(
            id: 'm2',
            role: ChatRole.assistant,
            text: 'Pada label minuman susu, angka gula umumnya adalah total gula yang ikut menghitung laktosa alami dari susu segar, bukan hanya gula tambahan.',
            createdAt: now.subtract(const Duration(hours: 4, minutes: 59)),
          ),
        ],
      ),
    ];
  }
}
