import 'package:flutter/material.dart';
import '../models/hold.dart';

class HoldMarker extends StatelessWidget {
  final HoldPoint hold;
  final int index;
  final VoidCallback? onLongPress;
  final Function(DragUpdateDetails)? onDragUpdate;
  final VoidCallback? onTap;

  const HoldMarker({
    super.key,
    required this.hold,
    required this.index,
    this.onLongPress,
    this.onDragUpdate,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: hold.x - hold.size / 2,
      top: hold.y - hold.size / 2,
      child: GestureDetector(
        onTap: onTap,
        onPanUpdate: onDragUpdate,
        onLongPress: onLongPress,
        child: Container(
          width: hold.size,
          height: hold.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hold.markerColor.withOpacity(0.85),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: Text(
            "${index + 1}",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
