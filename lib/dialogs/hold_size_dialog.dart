import 'package:flutter/material.dart';
import '../models/hold.dart';

Future<void> showHoldSizeDialog({
  required BuildContext context,
  required HoldPoint hold,
  required VoidCallback onChanged,
}) async {
  double tempSize = hold.size;

  await showModalBottomSheet(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "홀드 크기 조절",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Slider(
                  min: 5,
                  max: 80,
                  value: tempSize,
                  onChanged: (value) {
                    setModalState(() {
                      tempSize = value;
                    });

                    hold.size = value;
                    onChanged();
                  },
                ),
                Text("크기: ${tempSize.toInt()}"),
              ],
            ),
          );
        },
      );
    },
  );
}
