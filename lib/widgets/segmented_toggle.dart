import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class SegmentItem<T> {
  final T value;
  final String label;

  const SegmentItem({required this.value, required this.label});
}

/// Switch pil tersegmentasi sesuai desain referensi (pil aktif hitam #18181B).
class SegmentedToggle<T> extends StatelessWidget {
  final List<SegmentItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final bool compact;

  const SegmentedToggle({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 3 : 4),
      decoration: BoxDecoration(
        color: compact ? AppColors.segmentTrack : AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: compact ? null : Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          for (final item in items)
            compact
                ? _SegmentButton(
                    label: item.label,
                    selected: item.value == selectedValue,
                    compact: true,
                    onTap: () => onChanged(item.value),
                  )
                : Expanded(
                    child: _SegmentButton(
                      label: item.label,
                      selected: item.value == selectedValue,
                      compact: false,
                      onTap: () => onChanged(item.value),
                    ),
                  ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 11 : 14,
          vertical: compact ? 5.5 : 8.5,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: compact ? 11 : 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.surface : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
