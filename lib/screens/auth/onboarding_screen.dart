import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../../widgets/segmented_toggle.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const OnboardingScreen({super.key, required this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageCtrl = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  List<_OnboardingSlide> _slides(bool isId) {
    if (isId) {
      return const [
        _OnboardingSlide(
          icon: Icons.document_scanner_outlined,
          title: 'Baca Label Lebih Cepat',
          description: 'Pindai tabel nilai gizi dan komposisi minuman kemasan untuk melihat jumlah gula secara instan.',
        ),
        _OnboardingSlide(
          icon: Icons.local_drink_outlined,
          title: 'Visualisasi Batas Harian',
          description: 'Bandingkan kandungan gula dengan batas harian AHA sesuai usia dan jenis kelaminmu dalam gram atau sendok teh.',
        ),
        _OnboardingSlide(
          icon: Icons.chat_bubble_outline,
          title: 'Edukasi & Tanya AI',
          description: 'Pahami istilah pemanis tersembunyi lewat materi ringkas dan asisten AI edukatif dengan batasan keamanan medis.',
        ),
      ];
    }

    return const [
      _OnboardingSlide(
        icon: Icons.document_scanner_outlined,
        title: 'Read Labels Faster',
        description: 'Scan nutrition facts and ingredient lists on packaged drinks to spot sugar content right away.',
      ),
      _OnboardingSlide(
        icon: Icons.local_drink_outlined,
        title: 'Visualize Daily Limits',
        description: 'Compare sugar content against your daily AHA limit based on age and gender in grams or teaspoons.',
      ),
      _OnboardingSlide(
        icon: Icons.chat_bubble_outline,
        title: 'Learn & Ask AI',
        description: 'Understand hidden sweeteners through concise guides and an educational AI assistant with medical guardrails.',
      ),
    ];
  }

  void _nextOrFinish(int total) {
    if (_currentPage < total - 1) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    } else {
      widget.onFinished();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isId = state.lang == AppLanguage.id;
    final slides = _slides(isId);
    final isLast = _currentPage == slides.length - 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SegmentedToggle<AppLanguage>(
                    compact: true,
                    selectedValue: state.lang,
                    onChanged: state.setLanguage,
                    items: const [
                      SegmentItem(value: AppLanguage.id, label: 'ID'),
                      SegmentItem(value: AppLanguage.en, label: 'EN'),
                    ],
                  ),
                  TextButton(
                    onPressed: widget.onFinished,
                    child: Text(
                      isId ? 'Lewati' : 'Skip',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageCtrl,
                  itemCount: slides.length,
                  onPageChanged: (idx) => setState(() => _currentPage = idx),
                  itemBuilder: (context, index) {
                    final slide = slides[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Icon(
                              slide.icon,
                              size: 44,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            slide.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            slide.description,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(slides.length, (idx) {
                  final active = idx == _currentPage;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: active ? AppColors.ink : AppColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _nextOrFinish(slides.length),
                  child: Text(
                    isLast
                        ? (isId ? 'Mulai' : 'Get Started')
                        : (isId ? 'Lanjut' : 'Next'),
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

class _OnboardingSlide {
  final IconData icon;
  final String title;
  final String description;

  const _OnboardingSlide({
    required this.icon,
    required this.title,
    required this.description,
  });
}
