import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/aha_calculator.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state.dart';
import '../../widgets/bottle_visualizer.dart';
import '../../widgets/segmented_toggle.dart';
import '../simulate/result_screen.dart';
import 'compare_tab.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppState state,
    String simulationId,
    String drinkName,
  ) async {
    final isId = state.lang == AppLanguage.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isId ? 'Hapus Riwayat?' : 'Delete History?'),
        content: Text(
          isId
              ? 'Riwayat simulasi "$drinkName" akan dihapus secara permanen.'
              : 'Simulation history "$drinkName" will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isId ? 'Batal' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB42318),
            ),
            child: Text(isId ? 'Hapus' : 'Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await state.deleteSimulation(simulationId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;
    final limitG = state.ahaLimit.limitG;

    final filtered = state.history.where((item) {
      if (_query.isEmpty) return true;
      return item.name.toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: SegmentedToggle<int>(
            selectedValue: state.historySubTab,
            onChanged: state.setHistorySubTab,
            items: [
              SegmentItem(value: 0, label: s.tabHistoryList),
              SegmentItem(value: 1, label: s.tabCompare),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: state.historySubTab,
            children: [
              // Sub-tab 0: Daftar Riwayat Simulasi
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 12),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: s.search,
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(
                            color: AppColors.ink,
                            width: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (state.historyError != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFECDD3)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                state.historyError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF9F1239),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: state.clearHistoryError,
                              icon: const Icon(Icons.close, size: 16),
                              color: const Color(0xFF9F1239),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Expanded(
                    child: state.isLoadingHistory && state.history.isEmpty
                        ? const Center(child: CircularProgressIndicator())
                        : RefreshIndicator(
                            onRefresh: () => state.loadHistory(force: true),
                            child: filtered.isEmpty
                                ? ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    children: [
                                      SizedBox(
                                        height: 280,
                                        child: Center(
                                          child: Text(
                                            s.emptyHistory,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : ListView.separated(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      24,
                                    ),
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 10),
                                    itemBuilder: (context, index) {
                                      final item = filtered[index];
                                      final pct = AhaCalculator.percentOfLimit(
                                        sugarG: item.sugarG,
                                        limitG: limitG,
                                      );
                                      final sugarText =
                                          AhaCalculator.formatSugar(
                                            item.sugarG,
                                            state.unit,
                                            lang: state.lang,
                                          );
                                      final pctText = pct == null
                                          ? s.avoidAddedSugar
                                          : '${pct.round()}% AHA';

                                      final isLatest =
                                          state.history.isNotEmpty &&
                                          item.id == state.history.first.id;

                                      return Card(
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            22,
                                          ),
                                          onTap: () {
                                            state.openSimulation(item);
                                            Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    ResultScreen(drink: item),
                                              ),
                                            );
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              10,
                                              10,
                                              10,
                                              10,
                                            ),
                                            child: Row(
                                              children: [
                                                BottleVisualizer(
                                                  drink: item,
                                                  lang: state.lang,
                                                  width: 58,
                                                  height: 76,
                                                  showCallouts: false,
                                                  showScaleLabel: false,
                                                  showLegend: false,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      if (isLatest) ...[
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 8,
                                                                vertical: 2,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: AppColors
                                                                .periwinkle,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  999,
                                                                ),
                                                          ),
                                                          child: Text(
                                                            state.lang ==
                                                                    AppLanguage
                                                                        .id
                                                                ? 'Terbaru'
                                                                : 'Latest',
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 9.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color:
                                                                      AppColors
                                                                          .ink,
                                                                ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                      ],
                                                      Text(
                                                        item.name,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 13.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppColors.ink,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 3),
                                                      Text(
                                                        '${item.servingSizeMl.toStringAsFixed(0)} ml · ${_formatDate(item.createdAt)}',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          color: AppColors
                                                              .textSecondary,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.end,
                                                  children: [
                                                    Text(
                                                      sugarText,
                                                      style: const TextStyle(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AppColors.ink,
                                                      ),
                                                    ),
                                                    Text(
                                                      pctText,
                                                      style: const TextStyle(
                                                        fontSize: 10.5,
                                                        color: AppColors
                                                            .textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                IconButton(
                                                  tooltip:
                                                      state.lang ==
                                                          AppLanguage.id
                                                      ? 'Hapus'
                                                      : 'Delete',
                                                  icon: const Icon(
                                                    Icons.delete_outline,
                                                    size: 18,
                                                    color: Color(0xFF94A3B8),
                                                  ),
                                                  onPressed: () =>
                                                      _confirmDelete(
                                                        context,
                                                        state,
                                                        item.id,
                                                        item.name,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                  ),
                ],
              ),

              // Sub-tab 1: Bandingkan
              const CompareTab(),
            ],
          ),
        ),
      ],
    );
  }
}
