import 'dart:io';

import 'package:flutter/material.dart';

Future<void> showFullscreenImageViewer({
  required BuildContext context,
  required String imagePath,
  String title = '사진 보기',
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => FullscreenImageViewer(imagePath: imagePath, title: title),
    ),
  );
}

class FullscreenImageViewer extends StatelessWidget {
  const FullscreenImageViewer({
    super.key,
    required this.imagePath,
    required this.title,
  });

  final String imagePath;
  final String title;

  @override
  Widget build(BuildContext context) {
    final file = File(imagePath);
    final hasImage = imagePath.trim().isNotEmpty && file.existsSync();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: '닫기',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: hasImage
              ? InteractiveViewer(
                  minScale: 0.7,
                  maxScale: 5,
                  child: Image.file(
                    file,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const _ImagePlaceholder(),
                  ),
                )
              : const _ImagePlaceholder(),
        ),
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.image_not_supported_outlined,
          color: Colors.white54,
          size: 56,
        ),
        SizedBox(height: 12),
        Text('표시할 사진이 없습니다.', style: TextStyle(color: Colors.white70)),
      ],
    );
  }
}
