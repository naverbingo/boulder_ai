import 'package:flutter/material.dart';
import '../models/hold.dart';

class ModeButton extends StatelessWidget {
  final String title;
  final HoldType type;
  final HoldType selected;
  final VoidCallback onTap;

  const ModeButton({
    super.key,
    required this.title,
    required this.type,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = selected == type;

    return ElevatedButton(
      onPressed: onTap,

      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected
            ? type == HoldType.start
                  ? Colors.green
                  : type == HoldType.top
                  ? Colors.red
                  : Colors.orange
            : Colors.grey.shade200,

        foregroundColor: isSelected ? Colors.white : Colors.black,
      ),

      child: Text(title),
    );
  }
}
