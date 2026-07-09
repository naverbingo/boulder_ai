import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:onnxruntime/onnxruntime.dart';

import '../models/hold.dart';

class VisionService {
  static const _modelAssetPath = 'assets/models/yolov11_holds.onnx';
  static const _inputSize = 640;
  static const _confidenceThreshold = 0.35;
  static const _iouThreshold = 0.45;

  OrtSession? _session;
  OrtSessionOptions? _sessionOptions;
  bool _envInitialized = false;

  Future<List<HoldPoint>> detectHoldsAI(String imagePath) async {
    if (!await _hasModelAsset()) {
      return detectHoldsMock();
    }

    // TODO: Replace the sample fallback with the real YOLOv11 ONNX model output
    // once assets/models/yolov11_holds.onnx is available and class mapping is
    // finalized for climbing holds.
    try {
      final sourceImage = await _readImage(imagePath);
      final session = await _loadSession();
      final inputTensor = _createInputTensor(sourceImage);
      final runOptions = OrtRunOptions();

      List<OrtValue?>? outputs;
      try {
        outputs = await session.runAsync(runOptions, {
          session.inputNames.first: inputTensor,
        });
        final outputValue = outputs?.firstOrNull?.value;
        if (outputValue == null) return detectHoldsMock();

        final detections = _parseYoloOutput(
          outputValue,
          sourceImage.width,
          sourceImage.height,
        );

        final holds = _nonMaxSuppression(detections)
            .map(
              (detection) => HoldPoint(
                x: detection.centerX,
                y: detection.centerY,
                type: HoldType.normal,
                size: math.max(HoldPoint.defaultSize, detection.size),
              ),
            )
            .toList();

        return holds.isEmpty ? detectHoldsMock() : holds;
      } finally {
        inputTensor.release();
        runOptions.release();
        outputs?.forEach((output) => output?.release());
      }
    } catch (_) {
      return detectHoldsMock();
    }
  }

  List<HoldPoint> detectHoldsMock() {
    return [
      HoldPoint(x: 80, y: 120, type: HoldType.start),
      HoldPoint(x: 130, y: 120, type: HoldType.start),
      HoldPoint(x: 100, y: 200, type: HoldType.normal),
      HoldPoint(x: 180, y: 260, type: HoldType.normal),
      HoldPoint(x: 240, y: 180, type: HoldType.normal),
      HoldPoint(x: 260, y: 80, type: HoldType.top),
    ];
  }

  Future<bool> _hasModelAsset() async {
    try {
      await rootBundle.load(_modelAssetPath);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<img.Image> _readImage(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) {
      throw const FormatException('이미지 파일을 읽을 수 없습니다.');
    }
    return image;
  }

  Future<OrtSession> _loadSession() async {
    final session = _session;
    if (session != null) return session;

    if (!_envInitialized) {
      OrtEnv.instance.init();
      _envInitialized = true;
    }

    final modelData = await rootBundle.load(_modelAssetPath);
    final modelBytes = modelData.buffer.asUint8List();
    final options = OrtSessionOptions()
      ..setSessionGraphOptimizationLevel(GraphOptimizationLevel.ortEnableAll);

    _sessionOptions = options;
    return _session = OrtSession.fromBuffer(modelBytes, options);
  }

  OrtValueTensor _createInputTensor(img.Image sourceImage) {
    final resized = img.copyResize(
      sourceImage,
      width: _inputSize,
      height: _inputSize,
      interpolation: img.Interpolation.linear,
    );
    final input = Float32List(1 * 3 * _inputSize * _inputSize);
    var index = 0;

    for (var channel = 0; channel < 3; channel++) {
      for (var y = 0; y < _inputSize; y++) {
        for (var x = 0; x < _inputSize; x++) {
          final pixel = resized.getPixel(x, y);
          final value = switch (channel) {
            0 => pixel.r,
            1 => pixel.g,
            _ => pixel.b,
          };
          input[index++] = value / 255.0;
        }
      }
    }

    return OrtValueTensor.createTensorWithDataList(input, [
      1,
      3,
      _inputSize,
      _inputSize,
    ]);
  }

  List<_Detection> _parseYoloOutput(
    Object output,
    int imageWidth,
    int imageHeight,
  ) {
    final tensor = _unwrapBatch(output);
    final rows = _toDetectionRows(tensor);
    final detections = <_Detection>[];

    for (final row in rows) {
      if (row.length < 5) continue;

      final score = _scoreFor(row);
      if (score < _confidenceThreshold) continue;

      final centerX = _scaleCoordinate(row[0], imageWidth);
      final centerY = _scaleCoordinate(row[1], imageHeight);
      final width = _scaleCoordinate(row[2], imageWidth);
      final height = _scaleCoordinate(row[3], imageHeight);
      final left = centerX - width / 2;
      final top = centerY - height / 2;

      detections.add(
        _Detection(
          left: left.clamp(0, imageWidth.toDouble()).toDouble(),
          top: top.clamp(0, imageHeight.toDouble()).toDouble(),
          right: (left + width).clamp(0, imageWidth.toDouble()).toDouble(),
          bottom: (top + height).clamp(0, imageHeight.toDouble()).toDouble(),
          score: score,
        ),
      );
    }

    return detections;
  }

  Object _unwrapBatch(Object output) {
    if (output is List && output.length == 1 && output.first is List) {
      return output.first as Object;
    }
    return output;
  }

  List<List<double>> _toDetectionRows(Object tensor) {
    if (tensor is! List || tensor.isEmpty) return const [];

    if (tensor.first is List) {
      final matrix = tensor
          .whereType<List>()
          .map((row) => row.map((value) => (value as num).toDouble()).toList())
          .toList();

      if (matrix.length <= 128 && matrix.first.length > matrix.length) {
        return _transpose(matrix);
      }

      return matrix;
    }

    return const [];
  }

  List<List<double>> _transpose(List<List<double>> matrix) {
    final rows = matrix.length;
    final columns = matrix.first.length;
    return List.generate(
      columns,
      (column) => List.generate(rows, (row) => matrix[row][column]),
    );
  }

  double _scoreFor(List<double> row) {
    if (row.length == 5) return row[4];

    final classScores = row.skip(4);
    return classScores.fold<double>(0, math.max);
  }

  double _scaleCoordinate(double value, int imageDimension) {
    if (value <= 1) return value * imageDimension;
    return value * imageDimension / _inputSize;
  }

  List<_Detection> _nonMaxSuppression(List<_Detection> detections) {
    final sorted = [...detections]..sort((a, b) => b.score.compareTo(a.score));
    final selected = <_Detection>[];

    for (final detection in sorted) {
      final overlaps = selected.any(
        (selectedDetection) =>
            _intersectionOverUnion(detection, selectedDetection) >
            _iouThreshold,
      );
      if (!overlaps) selected.add(detection);
    }

    return selected;
  }

  double _intersectionOverUnion(_Detection a, _Detection b) {
    final left = math.max(a.left, b.left);
    final top = math.max(a.top, b.top);
    final right = math.min(a.right, b.right);
    final bottom = math.min(a.bottom, b.bottom);
    final intersectionWidth = math.max(0, right - left);
    final intersectionHeight = math.max(0, bottom - top);
    final intersection = intersectionWidth * intersectionHeight;
    final union = a.area + b.area - intersection;

    if (union <= 0) return 0;
    return intersection / union;
  }

  void dispose() {
    _session?.release();
    _session = null;
    _sessionOptions?.release();
    _sessionOptions = null;
  }
}

class _Detection {
  const _Detection({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.score,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;
  final double score;

  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
  double get size => math.max(right - left, bottom - top);
  double get area => math.max(0, right - left) * math.max(0, bottom - top);
}
