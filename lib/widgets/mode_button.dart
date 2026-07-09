import 'package:flutter/material.dart';
import '../models/hold.dart';

class ModeButton extends StatelessWidget {
  const ModeButton({
    super.key,
    required this.title,
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final HoldType type;
  final HoldType selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isSelected = selected == type;

    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected ? _selectedColor : const Color(0xFF252A32),
        foregroundColor: isSelected ? Colors.black : const Color(0xFFD5DAE3),
        elevation: isSelected ? 2 : 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: const StadiumBorder(),
      ),
      child: Text(title),
    );
  }

  Color get _selectedColor {
    return switch (type) {
      HoldType.start => Colors.greenAccent.shade400,
      HoldType.top => Colors.redAccent.shade100,
      HoldType.normal => Colors.orangeAccent.shade100,
    };
  }
}
