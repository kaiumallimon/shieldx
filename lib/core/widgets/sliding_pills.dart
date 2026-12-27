import 'package:material_ui/material_ui.dart';

class SlidingPillItem {
  const SlidingPillItem({required this.label, this.icon});

  final String label;
  final Widget? icon;
}

/// Pill selector with a sliding thumb, same animation as the generator
/// tab switcher: 300ms, easeOutCubic, no ripple, no shadow.
class SlidingPills extends StatefulWidget {
  const SlidingPills({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<SlidingPillItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  State<SlidingPills> createState() => _SlidingPillsState();
}

class _SlidingPillsState extends State<SlidingPills> {
  final _stackKey = GlobalKey();
  List<GlobalKey> _keys = const [];
  Rect? _thumb;

  @override
  void initState() {
    super.initState();
    _syncKeys();
  }

  @override
  void didUpdateWidget(SlidingPills oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) _syncKeys();
    _measure();
  }

  void _syncKeys() {
    _keys = List.generate(widget.items.length, (_) => GlobalKey());
    _measure();
  }

  void _measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.selectedIndex >= _keys.length) return;
      final stackBox =
          _stackKey.currentContext?.findRenderObject() as RenderBox?;
      final itemBox =
          _keys[widget.selectedIndex].currentContext?.findRenderObject()
              as RenderBox?;
      if (stackBox == null || itemBox == null || !itemBox.hasSize) return;
      final offset = itemBox.localToGlobal(Offset.zero, ancestor: stackBox);
      final rect = offset & itemBox.size;
      if (rect != _thumb) setState(() => _thumb = rect);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    _measure();
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Stack(
        key: _stackKey,
        children: [
          if (_thumb != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              left: _thumb!.left,
              top: _thumb!.top,
              width: _thumb!.width,
              height: _thumb!.height,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                GestureDetector(
                  key: _keys[i],
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onChanged(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.items[i].icon != null) ...[
                          widget.items[i].icon!,
                          const SizedBox(width: 6),
                        ],
                        Text(
                          widget.items[i].label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: i == widget.selectedIndex
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: i == widget.selectedIndex ? 1 : 0.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
