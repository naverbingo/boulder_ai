import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:image_picker/image_picker.dart';

import '../models/hold.dart';

final editorProvider = StateNotifierProvider<EditorController, EditorState>((
  ref,
) {
  return EditorController();
});

class EditorState {
  final File? selectedImage;
  final List<HoldPoint> holds;
  final HoldType currentType;

  EditorState({
    this.selectedImage,
    this.holds = const [],
    this.currentType = HoldType.normal,
  });

  EditorState copyWith({
    File? selectedImage,
    List<HoldPoint>? holds,
    HoldType? currentType,
  }) {
    return EditorState(
      selectedImage: selectedImage ?? this.selectedImage,
      holds: holds ?? this.holds,
      currentType: currentType ?? this.currentType,
    );
  }
}

class EditorController extends StateNotifier<EditorState> {
  EditorController() : super(EditorState());

  final ImagePicker picker = ImagePicker();

  Future<void> selectImage() async {
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;

    state = EditorState(
      selectedImage: File(image.path),
      holds: [],
      currentType: HoldType.start,
    );
  }

  Future<void> takePhoto() async {
    final XFile? image = await picker.pickImage(source: ImageSource.camera);
    if (image == null) return;

    state = EditorState(
      selectedImage: File(image.path),
      holds: [],
      currentType: HoldType.start,
    );
  }

  void changeMode(HoldType type) {
    state = state.copyWith(currentType: type);
  }

  String? addHold(double x, double y) {
    if (state.selectedImage == null) return "먼저 사진을 선택해주세요.";

    final startCount = state.holds
        .where((hold) => hold.type == HoldType.start)
        .length;
    final topCount = state.holds
        .where((hold) => hold.type == HoldType.top)
        .length;

    if (state.currentType == HoldType.start && startCount >= 2) {
      return "START 홀드는 최대 2개까지만 지정할 수 있어요.";
    }

    if (state.currentType == HoldType.top && topCount >= 1) {
      return "TOP 홀드는 1개만 지정할 수 있어요.";
    }

    final newHold = HoldPoint(x: x, y: y, type: state.currentType);

    state = state.copyWith(holds: [...state.holds, newHold]);

    return null;
  }

  void removeHold(HoldPoint hold) {
    state = state.copyWith(
      holds: state.holds.where((item) => item != hold).toList(),
    );
  }

  void moveHold(HoldPoint hold, double dx, double dy) {
    hold.x += dx;
    hold.y += dy;
    state = state.copyWith(holds: [...state.holds]);
  }

  void updateHold() {
    state = state.copyWith(holds: [...state.holds]);
  }

  void undoHold() {
    if (state.holds.isEmpty) return;
    final newHolds = [...state.holds];
    newHolds.removeLast();
    state = state.copyWith(holds: newHolds);
  }

  void clearHolds() {
    state = state.copyWith(holds: []);
  }

  void detectHoldsMock() {
    if (state.selectedImage == null) return;

    state = state.copyWith(
      holds: [
        HoldPoint(x: 80, y: 120, type: HoldType.start),
        HoldPoint(x: 130, y: 120, type: HoldType.start),
        HoldPoint(x: 100, y: 200, type: HoldType.normal),
        HoldPoint(x: 180, y: 260, type: HoldType.normal),
        HoldPoint(x: 240, y: 180, type: HoldType.normal),
        HoldPoint(x: 260, y: 80, type: HoldType.top),
      ],
      currentType: HoldType.normal,
    );
  }

  String? validateRoute() {
    final startCount = state.holds
        .where((hold) => hold.type == HoldType.start)
        .length;
    final topCount = state.holds
        .where((hold) => hold.type == HoldType.top)
        .length;
    final normalCount = state.holds
        .where((hold) => hold.type == HoldType.normal)
        .length;

    if (startCount < 1) return "START 홀드를 최소 1개 지정해주세요.";
    if (topCount != 1) return "TOP 홀드를 1개 지정해주세요.";
    if (normalCount < 1) return "일반 홀드를 최소 1개 이상 지정해주세요.";

    return null;
  }
}
