import 'package:flutter/material.dart';

import '../models/hold.dart';

Future<void> showHoldSizeDialog({
  required BuildContext context,
  required HoldPoint hold,
  required VoidCallback onChangeStart,
  required VoidCallback onChanged,
}) async {
  double tempSize = HoldPoint.normalizeSize(hold.size).clamp(20, 80);

  await showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF171A1F),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '홀드 크기 조절',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFFE9EDF5),
                      inactiveTrackColor: const Color(0xFF3A414C),
                      thumbColor: Colors.white,
                      overlayColor: Colors.white.withValues(alpha: 0.12),
                    ),
                    child: Slider(
                      min: 20,
                      max: 80,
                      value: tempSize,
                      onChangeStart: (_) => onChangeStart(),
                      onChanged: (value) {
                        setModalState(() => tempSize = value);
                        hold.size = value;
                        onChanged();
                      },
                    ),
                  ),
                  Text(
                    '크기: ${tempSize.toInt()}',
                    style: const TextStyle(color: Color(0xFFD5DAE3)),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
