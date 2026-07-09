import 'package:flutter/material.dart';

class EmptyEditorState extends StatelessWidget {
  const EmptyEditorState({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 160;
        final iconSize = compact ? 40.0 : 120.0;

        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.terrain,
                size: iconSize,
                color: Colors.orangeAccent.shade100,
              ),
              SizedBox(height: compact ? 6 : 20),
              const Text(
                '클라이밍 벽 사진을 선택해주세요',
                style: TextStyle(color: Color(0xFFD5DAE3), fontSize: 18),
              ),
            ],
          ),
        );
      },
    );
  }
}
