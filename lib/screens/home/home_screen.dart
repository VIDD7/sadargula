import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/aha_calculator.dart';
import '../../models/drink_simulation.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../insight/article_detail_screen.dart';
import '../simulate/result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Palet diselaraskan penuh dengan sistem tema utama Sadar Gula (#F2F5FA + 4 pastel)
  static const Color _surfaceBorder = AppColors.border;
  static const Color _mutedInk = AppColors.textSecondary;

  static const List<_SoftTone> _tones = [
    _SoftTone(
      bg: AppColors.periwinkle,
      border: AppColors.border,
      accent: AppColors.ink,
    ),
    _SoftTone(
      bg: AppColors.mint,
      border: AppColors.border,
      accent: AppColors.ink,
    ),
    _SoftTone(
      bg: AppColors.blush,
      border: AppColors.border,
      accent: AppColors.ink,
    ),
    _SoftTone(
      bg: AppColors.butter,
      border: AppColors.border,
      accent: AppColors.ink,
    ),
  ];

  // Default langsung menampilkan kategori "Sedang" agar konteks skala jelas sejak awal
  int _selectedTierIndex = 2;

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _firstName(String rawName) {
    final clean = rawName.trim();
    if (clean.isEmpty) return '';
    return clean.split(RegExp(r'\s+')).first;
  }

  String _fmtNum(double value, AppLanguage lang, {int decimals = 0}) {
    final raw = value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(decimals).replaceAll(RegExp(r'\.?0+$'), '');
    return lang == AppLanguage.id ? raw.replaceAll('.', ',') : raw;
  }

  String _formatScanDate(DateTime date, DateTime now, bool isId) {
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    if (_isSameDay(date, now)) {
      return isId ? 'Hari ini · $time' : 'Today · $time';
    }
    final yesterday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 1));
    if (_isSameDay(date, yesterday)) {
      return isId ? 'Kemarin · $time' : 'Yesterday · $time';
    }
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  List<DrinkSimulation> _findRecentScans(
    List<DrinkSimulation> history, {
    int maxCount = 4,
  }) {
    if (history.isEmpty) return const [];
    final sorted = List<DrinkSimulation>.from(history)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.take(maxCount).toList();
  }

  ImageProvider<Object>? _resolveAvatarImage(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    final clean = path.trim();
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return NetworkImage(clean);
    }
    final file = File(clean);
    if (file.existsSync()) {
      return FileImage(file);
    }
    return null;
  }

  List<_SugarTier> _sugarTiers(bool isId) {
    if (isId) {
      return const [
        _SugarTier(
          shortLabel: 'Bebas',
          shortRangeGram: '0 g',
          shortRangeSdt: '0 sdt',
          title: 'Bebas gula',
          rangeGram: '0 g',
          rangeSdt: '0 sdt',
          accent: Color(0xFF16A34A),
          softBg: AppColors.mint,
          note: 'Tidak mengandung gula per sajian. Tetap cek daftar komposisi jika terdapat pemanis alternatif.',
        ),
        _SugarTier(
          shortLabel: 'Rendah',
          shortRangeGram: '≤5 g',
          shortRangeSdt: '≤1,3',
          title: 'Kadar rendah',
          rangeGram: '≤5 g',
          rangeSdt: '≤1,25 sdt',
          accent: Color(0xFF2563EB),
          softBg: AppColors.periwinkle,
          note: 'Tergolong ringan untuk satu sajian minuman. Tetap perhatikan jumlah sajian di kemasan.',
        ),
        _SugarTier(
          shortLabel: 'Sedang',
          shortRangeGram: '6–12 g',
          shortRangeSdt: '1,5–3',
          title: 'Kadar sedang',
          rangeGram: '6–12 g',
          rangeSdt: '1,5–3 sdt',
          accent: Color(0xFFD97706),
          softBg: AppColors.butter,
          note: 'Porsi gula menengah per sajian. Jika satu botol berisi lebih dari satu sajian, total gulanya akan berlipat.',
        ),
        _SugarTier(
          shortLabel: 'Tinggi',
          shortRangeGram: '13–20 g',
          shortRangeSdt: '3,3–5',
          title: 'Kadar tinggi',
          rangeGram: '13–20 g',
          rangeSdt: '3,25–5 sdt',
          accent: Color(0xFFEA580C),
          softBg: Color(0xFFFFEDD5),
          note: 'Tergolong tinggi untuk satu kali minum. Pertimbangkan membandingkan dengan opsi yang lebih ringan.',
        ),
        _SugarTier(
          shortLabel: 'Ekstra',
          shortRangeGram: '>20 g',
          shortRangeSdt: '>5 sdt',
          title: 'Kadar sangat tinggi',
          rangeGram: '>20 g',
          rangeSdt: '>5 sdt',
          accent: Color(0xFFDC2626),
          softBg: AppColors.blush,
          note: 'Melebihi 5 sendok teh gula dalam satu sajian. Sebaiknya dibatasi atau dibagi porsinya.',
        ),
      ];
    }

    return const [
      _SugarTier(
        shortLabel: 'Free',
        shortRangeGram: '0 g',
        shortRangeSdt: '0 tsp',
        title: 'Sugar-free',
        rangeGram: '0 g',
        rangeSdt: '0 tsp',
        accent: Color(0xFF16A34A),
        softBg: AppColors.mint,
        note: 'Contains no sugar per serving. Still check the ingredients list for alternative sweeteners.',
      ),
      _SugarTier(
        shortLabel: 'Low',
        shortRangeGram: '≤5 g',
        shortRangeSdt: '≤1.3',
        title: 'Low sugar',
        rangeGram: '≤5 g',
        rangeSdt: '≤1.25 tsp',
        accent: Color(0xFF2563EB),
        softBg: AppColors.periwinkle,
        note: 'Generally light for a single serving. Always check the servings per container on the label.',
      ),
      _SugarTier(
        shortLabel: 'Mod',
        shortRangeGram: '6–12 g',
        shortRangeSdt: '1.5–3',
        title: 'Moderate sugar',
        rangeGram: '6–12 g',
        rangeSdt: '1.5–3 tsp',
        accent: Color(0xFFD97706),
        softBg: AppColors.butter,
        note: 'A moderate amount per serving. If one bottle contains multiple servings, total sugar adds up fast.',
      ),
      _SugarTier(
        shortLabel: 'High',
        shortRangeGram: '13–20 g',
        shortRangeSdt: '3.3–5',
        title: 'High sugar',
        rangeGram: '13–20 g',
        rangeSdt: '3.25–5 tsp',
        accent: Color(0xFFEA580C),
        softBg: Color(0xFFFFEDD5),
        note: 'On the high side for one serving. Consider comparing it with a lighter drink option.',
      ),
      _SugarTier(
        shortLabel: 'Very+',
        shortRangeGram: '>20 g',
        shortRangeSdt: '>5 tsp',
        title: 'Very high sugar',
        rangeGram: '>20 g',
        rangeSdt: '>5 tsp',
        accent: Color(0xFFDC2626),
        softBg: AppColors.blush,
        note: 'More than 5 teaspoons of sugar in a single serving. Best limited or shared.',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final isId = state.lang == AppLanguage.id;
    final aha = state.ahaLimit;
    final limitG = aha.limitG;
    final hasNumericLimit = limitG != null && limitG > 0;
    final unitIsGram = state.unit == SugarUnit.gram;

    final firstName = _firstName(state.user.name);
    final initial = state.user.name.trim().isNotEmpty
        ? state.user.name.trim()[0].toUpperCase()
        : '?';
    final avatarImage = _resolveAvatarImage(state.user.photoPath);

    final now = DateTime.now();
    final recentScans = _findRecentScans(state.history, maxCount: 4);
    final articles = state.articles;
    final tiers = _sugarTiers(isId);
    final activeIndex = _selectedTierIndex.clamp(0, tiers.length - 1);
    final selectedTier = tiers[activeIndex];

    return Container(
      color: AppColors.background,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 28),
        children: [
          // 1. Header: Avatar + Sapaan
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => state.setTab(4),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      border: Border.all(color: _surfaceBorder, width: 1.2),
                    ),
                    child: CircleAvatar(
                      radius: 23,
                      backgroundColor: AppColors.periwinkle,
                      backgroundImage: avatarImage,
                      child: avatarImage == null
                          ? Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          style: const TextStyle(
                            fontSize: 22,
                            color: AppColors.ink,
                            letterSpacing: -0.35,
                            height: 1.2,
                          ),
                          children: [
                            TextSpan(
                              text: firstName.isNotEmpty
                                  ? (isId ? 'Halo, ' : 'Hi, ')
                                  : (isId ? 'Halo!' : 'Hi!'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            if (firstName.isNotEmpty)
                              TextSpan(
                                text: firstName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isId
                            ? 'Mau cek minuman apa hari ini?'
                            : 'Checking a drink label today?',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: _mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Info Batas Konsumsi Gula Harian (AHA)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _surfaceBorder, width: 1.0),
              ),
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: _mutedInk,
                    height: 1.3,
                  ),
                  children: [
                    if (limitG == null)
                      TextSpan(
                        text: s.avoidAddedSugar,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      )
                    else ...[
                      TextSpan(
                        text: isId
                            ? 'Batas konsumsi gula harianmu adalah '
                            : 'Your daily sugar limit is ',
                      ),
                      TextSpan(
                        text: AhaCalculator.formatSugar(
                          limitG,
                          state.unit,
                          lang: state.lang,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 3. Panduan Kadar Gula (semua chip utuh dengan Wrap, tanpa 5 bar tambahan)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _surfaceBorder, width: 1.0),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isId ? 'Panduan kadar gula' : 'Sugar content guide',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isId
                        ? 'Per 1 sajian label gizi · 1 sdt ≈ 4 g'
                        : 'Per nutrition serving · 1 tsp ≈ 4 g',
                    style: const TextStyle(fontSize: 12.5, color: _mutedInk),
                  ),
                  const SizedBox(height: 13),

                  // Strip 5 kolom simetris penuh agar sejajar rapi tanpa baris gantung
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _surfaceBorder, width: 1.0),
                    ),
                    child: Row(
                      children: List.generate(tiers.length, (idx) {
                        final tier = tiers[idx];
                        final isSelected = activeIndex == idx;
                        final rangeLabel = unitIsGram
                            ? tier.shortRangeGram
                            : tier.shortRangeSdt;

                        return Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                setState(() => _selectedTierIndex = idx),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.ink
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: tier.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    tier.shortLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? AppColors.surface
                                          : AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    rangeLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: isSelected
                                          ? AppColors.surface.withValues(
                                              alpha: 0.78,
                                            )
                                          : _mutedInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Panel detail ringkas (tanpa kotak bertumpuk)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Container(
                      key: ValueKey<int>(activeIndex),
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: selectedTier.softBg.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: selectedTier.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  selectedTier.title,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                              Text(
                                '${selectedTier.rangeGram} · ${selectedTier.rangeSdt}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            selectedTier.note,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF334155),
                              height: 1.48,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),

          // 4. Mulai Cepat
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: _SectionHeader(
              title: isId ? 'Mulai cepat' : 'Quick actions',
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 98,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              children: [
                _SoftActionCard(
                  icon: Icons.document_scanner_outlined,
                  label: isId ? 'Scan Label' : 'Scan Label',
                  subtitle: isId ? 'Kamera & galeri' : 'Camera & gallery',
                  tone: _tones[0],
                  onTap: () => state.setTab(2),
                ),
                const SizedBox(width: 11),
                _SoftActionCard(
                  icon: Icons.chat_bubble_outline,
                  label: isId ? 'Tanya AI' : 'Ask AI',
                  subtitle: isId ? 'Seputar label gizi' : 'About drink labels',
                  tone: _tones[1],
                  onTap: () {
                    state.setInsightSubTab(1);
                    state.setTab(3);
                  },
                ),
                const SizedBox(width: 11),
                _SoftActionCard(
                  icon: Icons.compare_arrows_rounded,
                  label: isId ? 'Bandingkan' : 'Compare',
                  subtitle: isId ? '2 minuman' : '2 drinks',
                  tone: _tones[2],
                  onTap: () {
                    state.setHistorySubTab(1);
                    state.setTab(1);
                  },
                ),
                const SizedBox(width: 11),
                _SoftActionCard(
                  icon: Icons.menu_book_outlined,
                  label: isId ? 'Materi' : 'Guides',
                  subtitle: isId ? 'Baca panduan' : 'Read guides',
                  tone: _tones[3],
                  onTap: () {
                    state.setInsightSubTab(0);
                    state.setTab(3);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // 5. Terakhir Di-scan (0: empty state, 1: penuh, 2–4: geser samping)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: _SectionHeader(
              title: isId ? 'Terakhir di-scan' : 'Last scanned',
            ),
          ),
          const SizedBox(height: 10),
          if (recentScans.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _surfaceBorder, width: 1.0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isId
                          ? 'Belum ada riwayat scanning'
                          : 'No scanning history yet',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isId
                          ? 'Pindai label minuman kemasan untuk melihat simulasi kandungan gulanya di sini.'
                          : 'Scan a packaged drink label to view its sugar simulation here.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: _mutedInk,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => state.setTab(2),
                      icon: const Icon(Icons.photo_camera_outlined, size: 17),
                      label: Text(isId ? 'Scan Minuman' : 'Scan Drink'),
                    ),
                  ],
                ),
              ),
            )
          else if (recentScans.length == 1)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _RecentScanCard(
                drink: recentScans.first,
                dateText: _formatScanDate(
                  recentScans.first.createdAt,
                  now,
                  isId,
                ),
                servingText:
                    '${_fmtNum(recentScans.first.servingSizeMl, state.lang)} mL',
                sugarText: AhaCalculator.formatSugar(
                  recentScans.first.sugarG,
                  state.unit,
                  lang: state.lang,
                ),
                ahaPercentText: hasNumericLimit
                    ? '${(recentScans.first.sugarG / limitG * 100).round()}% AHA'
                    : null,
                tone: _tones[0],
                onTap: () {
                  final scan = recentScans.first;
                  state.openSimulation(scan);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ResultScreen(drink: scan),
                    ),
                  );
                },
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  for (int i = 0; i < recentScans.length; i++) ...[
                    if (i > 0) const SizedBox(width: 11),
                    _RecentScanCard(
                      width: 276,
                      drink: recentScans[i],
                      dateText: _formatScanDate(
                        recentScans[i].createdAt,
                        now,
                        isId,
                      ),
                      servingText:
                          '${_fmtNum(recentScans[i].servingSizeMl, state.lang)} mL',
                      sugarText: AhaCalculator.formatSugar(
                        recentScans[i].sugarG,
                        state.unit,
                        lang: state.lang,
                      ),
                      ahaPercentText: hasNumericLimit
                          ? '${(recentScans[i].sugarG / limitG * 100).round()}% AHA'
                          : null,
                      tone: _tones[0],
                      onTap: () {
                        final scan = recentScans[i];
                        state.openSimulation(scan);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ResultScreen(drink: scan),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),

          // 6. Wawasan (ID) / Insight (EN) — carousel geser berwarna lembut
          if (articles.isNotEmpty) ...[
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _SectionHeader(title: isId ? 'Wawasan' : 'Insight'),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 162,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: articles.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final article = articles[index];
                  final tone = _tones[(index + 1) % _tones.length];
                  return _ArticleCarouselCard(
                    category: article.category(state.lang),
                    title: article.title(state.lang),
                    summary: article.summary(state.lang),
                    pageText: '${index + 1}/${articles.length}',
                    tone: tone,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ArticleDetailScreen(article: article),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SoftTone {
  final Color bg;
  final Color border;
  final Color accent;

  const _SoftTone({
    required this.bg,
    required this.border,
    required this.accent,
  });
}

class _SugarTier {
  final String shortLabel;
  final String shortRangeGram;
  final String shortRangeSdt;
  final String title;
  final String rangeGram;
  final String rangeSdt;
  final Color accent;
  final Color softBg;
  final String note;

  const _SugarTier({
    required this.shortLabel,
    required this.shortRangeGram,
    required this.shortRangeSdt,
    required this.title,
    required this.rangeGram,
    required this.rangeSdt,
    required this.accent,
    required this.softBg,
    required this.note,
  });
}

class _SoftActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final _SoftTone tone;
  final VoidCallback onTap;

  const _SoftActionCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.tone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tone.bg,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          width: 132,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: tone.border, width: 1.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: tone.border, width: 1.0),
                ),
                child: Icon(icon, size: 17, color: tone.accent),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF525E6B),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentScanCard extends StatelessWidget {
  final DrinkSimulation drink;
  final String servingText;
  final String dateText;
  final String sugarText;
  final String? ahaPercentText;
  final _SoftTone tone;
  final double? width;
  final VoidCallback onTap;

  const _RecentScanCard({
    required this.drink,
    required this.servingText,
    required this.dateText,
    required this.sugarText,
    required this.ahaPercentText,
    required this.tone,
    this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          width: width,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.border, width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tone.bg,
                  shape: BoxShape.circle,
                  border: Border.all(color: tone.border, width: 1.0),
                ),
                child: Icon(
                  Icons.local_drink_outlined,
                  size: 20,
                  color: tone.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      drink.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$servingText · $dateText',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF525E6B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    sugarText,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  if (ahaPercentText != null)
                    Text(
                      ahaPercentText!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF525E6B),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right,
                size: 19,
                color: Color(0xFF525E6B),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArticleCarouselCard extends StatelessWidget {
  final String category;
  final String title;
  final String summary;
  final String pageText;
  final _SoftTone tone;
  final VoidCallback onTap;

  const _ArticleCarouselCard({
    required this.category,
    required this.title,
    required this.summary,
    required this.pageText,
    required this.tone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tone.bg,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          width: 268,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: tone.border, width: 1.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: tone.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    pageText,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
    );
  }
}
