import 'package:flutter/material.dart';

import '../core/utils/image_coordinate_mapper.dart';
import '../models/hold.dart';
import 'hold_marker.dart';

class EditorCanvas extends StatelessWidget {
  const EditorCanvas({
    super.key,
    required this.image,
    required this.holds,
    this.onAddHold,
    this.onEditHold,
    this.onMoveHoldStart,
    this.onMoveHold,
    this.onRemoveHold,
    this.selectedHoldId,
  });

  final ImageProvider image;
  final List<HoldPoint> holds;
  final ValueChanged<Offset>? onAddHold;
  final ValueChanged<HoldPoint>? onEditHold;
  final ValueChanged<HoldPoint>? onMoveHoldStart;
  final void Function(HoldPoint hold, Offset delta)? onMoveHold;
  final ValueChanged<HoldPoint>? onRemoveHold;
  final int? selectedHoldId;

  @override
  Widget build(BuildContext context) {
    return ImageCoordinateBuilder(
      imageProvider: image,
      builder: (context, mapper) {
        return GestureDetector(
          onTapDown: onAddHold == null
              ? null
              : (details) {
                  if (!mapper.containsScreenPoint(details.localPosition)) {
                    return;
                  }
                  onAddHold!(mapper.screenToNormalized(details.localPosition));
                },
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ColoredBox(
                  color: const Color(0xFF0B0D10),
                  child: Image(image: image, fit: BoxFit.contain),
                ),
              ),
              ...holds.asMap().entries.map((entry) {
                final index = entry.key;
                final hold = entry.value;
                final screenPosition = mapper.storedToScreen(
                  Offset(hold.x, hold.y),
                );

                return HoldMarker(
                  hold: hold,
                  index: index,
                  selected: hold.id == selectedHoldId,
                  screenPosition: screenPosition,
                  onTap: onEditHold == null ? null : () => onEditHold!(hold),
                  onDragStart: onMoveHoldStart == null
                      ? null
                      : (_) => onMoveHoldStart!(hold),
                  onDragUpdate: onMoveHold == null
                      ? null
                      : (details) => onMoveHold!(
                          hold,
                          mapper.screenDeltaToStoredDelta(
                            Offset(details.delta.dx, details.delta.dy),
                            Offset(hold.x, hold.y),
                          ),
                        ),
                  onLongPress: onRemoveHold == null
                      ? null
                      : () => onRemoveHold!(hold),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
