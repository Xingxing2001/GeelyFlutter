import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'design.dart';

/// Drag fully left to lock, fully right to unlock. Anything short springs back.
/// Screen readers expose explicit lock/unlock actions through the same callback.
class LockSlider extends StatefulWidget {
  final bool? locked;
  final bool enabled;
  final ValueChanged<bool> onLock;
  final String? disabledReason;
  const LockSlider({
    super.key,
    required this.locked,
    required this.onLock,
    this.enabled = true,
    this.disabledReason,
  });
  @override
  State<LockSlider> createState() => _LockSliderState();
}

class _LockSliderState extends State<LockSlider> {
  static const height = 64.0, knob = 54.0, pad = 5.0, threshold = .92;
  double x = 0;
  bool dragging = false, armed = false;

  @override
  void didUpdateWidget(LockSlider old) {
    super.didUpdateWidget(old);
    if (old.enabled != widget.enabled || old.locked != widget.locked) {
      x = 0;
      dragging = false;
      armed = false;
    }
  }

  void move(double delta, double travel) {
    if (travel <= 0 || !widget.enabled) return;
    final next = (x + delta / travel).clamp(-1.0, 1.0);
    final ready = next.abs() >= threshold;
    if (ready && !armed) HapticFeedback.mediumImpact();
    setState(() {
      x = next;
      armed = ready;
    });
  }

  void finish({required bool commit}) {
    if (!mounted) return;
    final fire = commit && armed && widget.enabled;
    final lock = x < 0;
    setState(() {
      x = 0;
      dragging = armed = false;
    });
    if (fire) widget.onLock(lock);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: '车锁控制',
      value: widget.enabled
          ? (widget.locked == null
                ? '状态待同步'
                : widget.locked!
                ? '已锁定'
                : '已解锁')
          : (widget.disabledReason ?? '暂不可用'),
      enabled: widget.enabled,
      excludeSemantics: true,
      customSemanticsActions: widget.enabled
          ? {
              const CustomSemanticsAction(label: '锁车'): () =>
                  widget.onLock(true),
              const CustomSemanticsAction(label: '解锁'): () =>
                  widget.onLock(false),
            }
          : null,
      child: LayoutBuilder(
        builder: (context, box) {
          final travel = math.max(0.0, (box.maxWidth - knob) / 2 - pad);
          Widget end(String icon, String label, bool right) {
            final near = right ? x > 0 : x < 0;
            // Highlight the action that would change something.
            final next = widget.locked == right && widget.locked != null;
            final color = widget.enabled && (near || (x == 0 && next))
                ? colors.primary
                : colors.onSurfaceVariant;
            final text = Text(
              label,
              style: type(14, color: color, weight: FontWeight.w500),
            );
            final mark = LineIcon(icon, size: 21, color: color);
            final arrow = Icon(
              right
                  ? Icons.keyboard_double_arrow_right_rounded
                  : Icons.keyboard_double_arrow_left_rounded,
              size: 18,
              color: color.withValues(alpha: .55),
            );
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  left: right ? knob / 2 + 4 : 10,
                  right: right ? 10 : knob / 2 + 4,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: right
                        ? [
                            arrow,
                            const SizedBox(width: 12),
                            text,
                            const SizedBox(width: 6),
                            mark,
                          ]
                        : [
                            mark,
                            const SizedBox(width: 6),
                            text,
                            const SizedBox(width: 12),
                            arrow,
                          ],
                  ),
                ),
              ),
            );
          }

          // A cancelled pointer reaches the recognizer as a normal drag end, so
          // disarm first. Only lifting the finger may send a command.
          return Listener(
            onPointerCancel: (_) => finish(commit: false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: widget.enabled && travel > 8
                  ? (d) => dragging =
                        (d.localPosition.dx - box.maxWidth / 2).abs() < knob
                  : null,
              onHorizontalDragUpdate: (d) {
                if (dragging) move(d.delta.dx, travel);
              },
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragEnd: (_) => finish(commit: dragging),
              onHorizontalDragCancel: () => finish(commit: false),
              child: Container(
                height: height,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(height / 2),
                  border: Border.all(color: colors.outlineVariant),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .18),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (x != 0)
                      Positioned(
                        top: (height - 2 - knob) / 2,
                        height: knob,
                        left: x < 0
                            ? box.maxWidth / 2 + x * travel - knob / 2
                            : null,
                        right: x > 0
                            ? box.maxWidth / 2 - x * travel - knob / 2
                            : null,
                        width: travel * x.abs(),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(knob / 2),
                            gradient: LinearGradient(
                              begin: x > 0
                                  ? Alignment.centerLeft
                                  : Alignment.centerRight,
                              end: x > 0
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              colors: [
                                colors.primary.withValues(alpha: 0),
                                colors.primary.withValues(alpha: .45),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Opacity(
                      opacity: (1 - x.abs() * 1.6).clamp(0, 1),
                      child: Row(
                        children: [
                          end('lock', '左滑锁车', false),
                          end('unlock', '右滑解锁', true),
                        ],
                      ),
                    ),
                    AnimatedSlide(
                      duration: dragging
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      offset: Offset(x * travel / knob, 0),
                      child: Container(
                        width: knob,
                        height: knob,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: widget.enabled
                                ? const [Color(0xff2f8bff), Color(0xff0059cf)]
                                : [
                                    colors.surfaceContainerHigh,
                                    colors.surfaceContainerHigh,
                                  ],
                          ),
                          boxShadow: widget.enabled
                              ? const [
                                  BoxShadow(
                                    color: Color(0x66006ce8),
                                    blurRadius: 14,
                                  ),
                                ]
                              : const [],
                        ),
                        child: Center(
                          child: x == 0 && widget.locked == null
                              ? Icon(
                                  Icons.help_outline_rounded,
                                  size: 26,
                                  color: widget.enabled
                                      ? Colors.white
                                      : colors.onSurfaceVariant,
                                )
                              : LineIcon(
                                  x < 0 || (x == 0 && widget.locked == true)
                                      ? 'lock'
                                      : 'unlock',
                                  size: 26,
                                  color: widget.enabled
                                      ? Colors.white
                                      : colors.onSurfaceVariant,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
