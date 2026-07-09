import 'package:flutter/material.dart';

typedef ImageCoordinateWidgetBuilder =
    Widget Function(BuildContext context, ImageCoordinateMapper mapper);

class ImageCoordinateMapper {
  const ImageCoordinateMapper({
    required this.containerSize,
    required this.imageSize,
    required this.imageRect,
  });

  final Size containerSize;
  final Size imageSize;
  final Rect imageRect;

  static Rect calculateImageRect({
    required Size containerSize,
    required Size imageSize,
    BoxFit fit = BoxFit.contain,
    Alignment alignment = Alignment.center,
  }) {
    if (containerSize.isEmpty || imageSize.isEmpty) {
      return Offset.zero & containerSize;
    }

    final fitted = applyBoxFit(fit, imageSize, containerSize);
    return alignment.inscribe(fitted.destination, Offset.zero & containerSize);
  }

  static bool isNormalized(Offset point) => point.dx <= 1 && point.dy <= 1;

  Offset normalizedToScreen(Offset point) {
    return Offset(
      imageRect.left + point.dx * imageRect.width,
      imageRect.top + point.dy * imageRect.height,
    );
  }

  Offset screenToNormalized(Offset point) {
    if (imageRect.width == 0 || imageRect.height == 0) return Offset.zero;
    return Offset(
      ((point.dx - imageRect.left) / imageRect.width).clamp(0.0, 1.0),
      ((point.dy - imageRect.top) / imageRect.height).clamp(0.0, 1.0),
    );
  }

  Offset storedToScreen(Offset point) {
    if (isNormalized(point)) return normalizedToScreen(point);

    // Legacy routes stored raw canvas pixels. Treat them as pixels measured
    // from the rendered image rect so BoxFit.contain letterboxing is respected.
    return Offset(imageRect.left + point.dx, imageRect.top + point.dy);
  }

  Offset screenDeltaToStoredDelta(Offset delta, Offset storedPoint) {
    if (!isNormalized(storedPoint)) return delta;
    if (imageRect.width == 0 || imageRect.height == 0) return Offset.zero;
    return Offset(delta.dx / imageRect.width, delta.dy / imageRect.height);
  }

  bool containsScreenPoint(Offset point) => imageRect.contains(point);
}

class ImageCoordinateBuilder extends StatefulWidget {
  const ImageCoordinateBuilder({
    super.key,
    required this.imageProvider,
    required this.builder,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  final ImageProvider imageProvider;
  final ImageCoordinateWidgetBuilder builder;
  final BoxFit fit;
  final Alignment alignment;

  @override
  State<ImageCoordinateBuilder> createState() => _ImageCoordinateBuilderState();
}

class _ImageCoordinateBuilderState extends State<ImageCoordinateBuilder> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _imageInfo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImage();
  }

  @override
  void didUpdateWidget(covariant ImageCoordinateBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageProvider != widget.imageProvider) {
      _resolveImage();
    }
  }

  @override
  void dispose() {
    _removeListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final containerSize = Size(constraints.maxWidth, constraints.maxHeight);
        final resolvedSize = _imageInfo == null
            ? containerSize
            : Size(
                _imageInfo!.image.width.toDouble(),
                _imageInfo!.image.height.toDouble(),
              );
        final imageRect = ImageCoordinateMapper.calculateImageRect(
          containerSize: containerSize,
          imageSize: resolvedSize,
          fit: widget.fit,
          alignment: widget.alignment,
        );

        return widget.builder(
          context,
          ImageCoordinateMapper(
            containerSize: containerSize,
            imageSize: resolvedSize,
            imageRect: imageRect,
          ),
        );
      },
    );
  }

  void _resolveImage() {
    _removeListener();
    final stream = widget.imageProvider.resolve(
      createLocalImageConfiguration(context),
    );
    final listener = ImageStreamListener(_handleImage);
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _removeListener() {
    final listener = _listener;
    if (listener != null) {
      _stream?.removeListener(listener);
    }
    _stream = null;
    _listener = null;
  }

  void _handleImage(ImageInfo imageInfo, bool synchronousCall) {
    if (!mounted) return;
    setState(() => _imageInfo = imageInfo);
  }
}
