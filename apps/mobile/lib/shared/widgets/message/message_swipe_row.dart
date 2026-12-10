import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// 왼쪽으로 밀면 오른쪽에 행동 버튼이 나타난다. 목록이 열린 행을 하나만 유지한다.
class MessageSwipeRow extends StatefulWidget {
  const MessageSwipeRow({
    super.key,
    required this.actionLabel,
    required this.onAction,
    required this.child,
    this.revealed = false,
    this.onRevealedChanged,
  });

  /// 오른쪽 빨간 버튼 글자 (예: 나가기).
  final String actionLabel;
  final VoidCallback? onAction;

  /// 미는 줄. 보통 `InquiryListItem`.
  final Widget child;
  final bool revealed;
  final ValueChanged<bool>? onRevealedChanged;

  @override
  State<MessageSwipeRow> createState() => _MessageSwipeRowState();
}

class _MessageSwipeRowState extends State<MessageSwipeRow>
    with SingleTickerProviderStateMixin {
  static const _actionWidth = 128.0;
  static const _travel = _actionWidth + AppSpacing.x2_5;
  bool _dragCancelled = false;
  late final _progress = AnimationController(
    vsync: this,
    value: widget.revealed ? 1 : 0,
    duration: kThemeAnimationDuration,
  );

  void _settle() =>
      _progress.animateTo(widget.revealed ? 1 : 0, curve: Curves.easeOut);

  @override
  void didUpdateWidget(MessageSwipeRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revealed != oldWidget.revealed ||
        widget.onRevealedChanged == null) {
      _dragCancelled = true;
      _settle();
    }
  }

  void _endDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final open = velocity == 0 ? _progress.value >= 0.5 : velocity < 0;
    if (!_dragCancelled && open != widget.revealed) {
      widget.onRevealedChanged?.call(open);
    }
    // 부모가 변경을 수락하면 didUpdateWidget에서 새 위치로 정착한다.
    _settle();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draggable = widget.onRevealedChanged != null;
    final action = widget.onAction;
    return Semantics(
      customSemanticsActions: !widget.revealed && action != null && draggable
          ? {CustomSemanticsAction(label: widget.actionLabel): action}
          : null,
      child: Listener(
        // 인식된 드래그는 시스템이 포인터를 취소해도 DragEnd로 전달된다.
        onPointerCancel: (_) => _dragCancelled = true,
        child: GestureDetector(
          dragStartBehavior: DragStartBehavior.down,
          excludeFromSemantics: true,
          onHorizontalDragStart: draggable
              ? (_) {
                  _dragCancelled = false;
                  _progress.stop();
                }
              : null,
          onHorizontalDragUpdate: draggable
              ? (details) => _progress.value =
                    (_progress.value - details.delta.dx / _travel).clamp(0, 1)
              : null,
          onHorizontalDragEnd: draggable ? _endDrag : null,
          onHorizontalDragCancel: draggable ? _settle : null,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _progress,
              builder: (context, row) => Stack(
                children: [
                  if (_progress.value > 0)
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      width: _actionWidth,
                      child: IgnorePointer(
                        ignoring: !widget.revealed,
                        child: _SwipeAction(
                          label: widget.actionLabel,
                          onTap: action,
                        ),
                      ),
                    ),
                  Transform.translate(
                    offset: Offset(-_travel * _progress.value, 0),
                    child: row,
                  ),
                ],
              ),
              child: Material(
                color: context.colors.backgroundNormal,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 밀면 나오는 빨간 버튼 (Figma 나가기).
class _SwipeAction extends StatelessWidget {
  const _SwipeAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      child: Material(
        color: colors.statusDestructive,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.x2_5),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.body1Medium.copyWith(
                  color: Theme.brightnessOf(context) == Brightness.dark
                      ? colors.labelNormal
                      : colors.staticWhite,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
