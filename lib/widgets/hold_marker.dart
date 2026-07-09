import 'package:flutter/material.dart';
import '../models/hold.dart';

class HoldMarker extends StatelessWidget {
  final HoldPoint hold;
  final int index;
  final bool selected;
  final VoidCallback? onLongPress;
  final Function(DragStartDetails)? onDragStart;
  final Function(DragUpdateDetails)? onDragUpdate;
  final VoidCallback? onTap;
  final Offset? screenPosition;

  const HoldMarker({
    super.key,
    required this.hold,
    required this.index,
    this.selected = false,
    this.onLongPress,
    this.onDragStart,
    this.onDragUpdate,
    this.onTap,
    this.screenPosition,
  });

  @override
  Widget build(BuildContext context) {
    final markerColor = hold.markerColor;
    final borderColor = switch (hold.color) {
      HoldColor.white => Colors.blueGrey.shade600,
      HoldColor.black => Colors.white,
      _ => selected ? Colors.white : Colors.white.withValues(alpha: 0.9),
    };
    final textColor = hold.color == HoldColor.white
        ? Colors.black87
        : Colors.white;

    final position = screenPosition ?? Offset(hold.x, hold.y);

    return Positioned(
      left: position.dx - hold.size / 2,
      top: position.dy - hold.size / 2,
      child: GestureDetector(
        onTap: onTap,
        onPanStart: onDragStart,
        onPanUpdate: onDragUpdate,
        onLongPress: onLongPress,
        child: Container(
          width: hold.size,
          height: hold.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: markerColor.withValues(alpha: 0.72),
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: selected ? 4 : 2.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: selected ? 12 : 7,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Text(
            "${index + 1}",
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
