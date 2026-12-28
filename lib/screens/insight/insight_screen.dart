import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_state.dart';
import '../../widgets/segmented_toggle.dart';
import 'articles_tab.dart';
import 'ask_ai_tab.dart';

class InsightScreen extends StatelessWidget {
  const InsightScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.strings;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: SegmentedToggle<int>(
            selectedValue: state.insightSubTab,
            onChanged: state.setInsightSubTab,
            items: [
              SegmentItem(value: 0, label: s.tabArticles),
              SegmentItem(value: 1, label: s.tabAskAi),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: state.insightSubTab,
            children: const [ArticlesTab(), AskAiTab()],
          ),
        ),
      ],
    );
  }
}
