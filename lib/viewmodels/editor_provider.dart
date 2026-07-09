import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:image_picker/image_picker.dart';

import '../models/hold.dart';
import '../models/gym.dart';
import '../models/route_model.dart';
import '../models/wall.dart';
import '../repositories/challenge_route_repository.dart';
import '../repositories/grade_color_repository.dart';
import '../repositories/gym_repository.dart';
import '../repositories/wall_repository.dart';
import '../services/ai_analysis_service.dart';
import '../services/route_repository.dart';
import '../services/vision_service.dart';

final routeRepositoryProvider = Provider<RouteRepository>((ref) {
  return RouteRepository.instance;
});

final gymRepositoryProvider = Provider<IGymRepository>((ref) {
  return const SeedGymRepository();
});

final wallRepositoryProvider = Provider<IWallRepository>((ref) {
  return const SeedWallRepository();
});

final gradeColorRepositoryProvider = Provider<IGradeColorRepository>((ref) {
  return const SeedGradeColorRepository();
});

final challengeRouteRepositoryProvider = Provider<IChallengeRouteRepository>((
  ref,
) {
  return SqliteChallengeRouteRepository(ref.watch(routeRepositoryProvider));
});

final routesProvider = FutureProvider<List<RouteModel>>((ref) {
  return ref.watch(challengeRouteRepositoryProvider).getChallengeRoutes();
});

final gymsProvider = FutureProvider<List<GymModel>>((ref) {
  return ref.watch(gymRepositoryProvider).getGyms();
});

final wallsProvider = FutureProvider<List<WallModel>>((ref) {
  return ref.watch(wallRepositoryProvider).getWalls();
});

final visionServiceProvider = Provider<VisionService>((ref) {
  return VisionService();
});

final aiAnalysisServiceProvider = Provider<AiAnalysisService>((ref) {
  return AiAnalysisService();
});

final editorProvider = StateNotifierProvider<EditorController, EditorState>((
  ref,
) {
  return EditorController(ref.read(visionServiceProvider));
});

enum EditorMode { add, edit, delete }

class EditorState {
  const EditorState({
    this.selectedImage,
    this.holds = const [],
    this.undoStack = const [],
    this.redoStack = const [],
    this.currentType = HoldType.normal,
    this.editorMode = EditorMode.add,
    this.isDetecting = false,
    this.editingRouteId,
    this.editingRouteName,
    this.editingGym,
    this.editingGymId,
    this.editingWallId,
    this.editingSectorName,
    this.editingGrade,
    this.editingDescription,
    this.editingCreatedAt,
    this.editingRouteColor = HoldColor.orange,
    this.isExistingRoute = false,
    this.selectedHoldId,
  });

  final File? selectedImage;
  final List<HoldPoint> holds;
  final List<List<HoldPoint>> undoStack;
  final List<List<HoldPoint>> redoStack;
  final HoldType currentType;
  final EditorMode editorMode;
  final bool isDetecting;
  final String? editingRouteId;
  final String? editingRouteName;
  final String? editingGym;
  final String? editingGymId;
  final String? editingWallId;
  final String? editingSectorName;
  final String? editingGrade;
  final String? editingDescription;
  final DateTime? editingCreatedAt;
  final HoldColor editingRouteColor;
  final bool isExistingRoute;
  final int? selectedHoldId;

  bool get isEditingRoute => editingRouteId != null && isExistingRoute;
  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  EditorState copyWith({
    File? selectedImage,
    List<HoldPoint>? holds,
    List<List<HoldPoint>>? undoStack,
    List<List<HoldPoint>>? redoStack,
    HoldType? currentType,
    EditorMode? editorMode,
    bool? isDetecting,
    String? editingRouteId,
    String? editingRouteName,
    String? editingGym,
    String? editingGymId,
    String? editingWallId,
    String? editingSectorName,
    String? editingGrade,
    String? editingDescription,
    DateTime? editingCreatedAt,
    HoldColor? editingRouteColor,
    bool? isExistingRoute,
    int? selectedHoldId,
    bool clearSelectedHold = false,
  }) {
    return EditorState(
      selectedImage: selectedImage ?? this.selectedImage,
      holds: holds ?? this.holds,
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
      currentType: currentType ?? this.currentType,
      editorMode: editorMode ?? this.editorMode,
      isDetecting: isDetecting ?? this.isDetecting,
      editingRouteId: editingRouteId ?? this.editingRouteId,
      editingRouteName: editingRouteName ?? this.editingRouteName,
      editingGym: editingGym ?? this.editingGym,
      editingGymId: editingGymId ?? this.editingGymId,
      editingWallId: editingWallId ?? this.editingWallId,
      editingSectorName: editingSectorName ?? this.editingSectorName,
      editingGrade: editingGrade ?? this.editingGrade,
      editingDescription: editingDescription ?? this.editingDescription,
      editingCreatedAt: editingCreatedAt ?? this.editingCreatedAt,
      editingRouteColor: editingRouteColor ?? this.editingRouteColor,
      isExistingRoute: isExistingRoute ?? this.isExistingRoute,
      selectedHoldId: clearSelectedHold
          ? null
          : selectedHoldId ?? this.selectedHoldId,
    );
  }
}

class EditorController extends StateNotifier<EditorState> {
  EditorController(this._visionService) : super(const EditorState());

  static const startLimitMessage = 'START 홀드는 최대 2개까지 지정할 수 있어요.';
  static const topLimitMessage = 'TOP 홀드는 1개만 지정할 수 있어요.';

  final VisionService _visionService;
  final ImagePicker _picker = ImagePicker();

  bool get canUndo => state.canUndo;
  bool get canRedo => state.canRedo;

  Future<void> selectImage() async {
    await _pickImage(ImageSource.gallery);
  }

  Future<void> takePhoto() async {
    await _pickImage(ImageSource.camera);
  }

  Future<void> _pickImage(ImageSource source) async {
    final image = await _picker.pickImage(source: source);
    if (image == null) return;

    final file = File(image.path);
    final isFreshEditor =
        state.selectedImage == null &&
        state.holds.isEmpty &&
        state.editingRouteId == null;

    if (isFreshEditor) {
      state = EditorState(
        selectedImage: file,
        holds: const [],
        currentType: HoldType.start,
        editorMode: EditorMode.add,
      );
      return;
    }

    state = state.copyWith(selectedImage: file);
  }

  void loadRoute(RouteModel route, {String? fallbackImagePath}) {
    state = EditorState(
      selectedImage: _imageFileFor(route.imagePath, fallbackImagePath),
      holds: _cloneHolds(route.holds),
      currentType: HoldType.normal,
      editorMode: EditorMode.edit,
      editingRouteId: route.id,
      editingRouteName: route.name,
      editingGym: route.gym,
      editingGymId: route.gymId,
      editingWallId: route.wallId,
      editingSectorName: route.sectorName,
      editingGrade: route.grade,
      editingDescription: route.description,
      editingCreatedAt: route.createdAt,
      editingRouteColor: route.routeColor,
      isExistingRoute: true,
    );
  }

  void loadRouteCopy(RouteModel route, {String? fallbackImagePath}) {
    final createdAt = DateTime.now();

    state = EditorState(
      selectedImage: _imageFileFor(route.imagePath, fallbackImagePath),
      holds: _cloneHolds(route.holds),
      currentType: HoldType.normal,
      editorMode: EditorMode.edit,
      editingRouteId: createdAt.microsecondsSinceEpoch.toString(),
      editingRouteName: '${route.name} 복사본',
      editingGym: route.gym,
      editingGymId: route.gymId,
      editingWallId: route.wallId,
      editingSectorName: route.sectorName,
      editingGrade: route.grade,
      editingDescription: route.description,
      editingCreatedAt: createdAt,
      editingRouteColor: route.routeColor,
      isExistingRoute: false,
    );
  }

  void loadWallDraft({required GymModel gym, required WallModel wall}) {
    final createdAt = DateTime.now();

    state = EditorState(
      selectedImage: _imageFileFor(wall.imagePath),
      holds: const [],
      currentType: HoldType.start,
      editorMode: EditorMode.add,
      editingRouteId: createdAt.microsecondsSinceEpoch.toString(),
      editingGym: gym.name,
      editingGymId: gym.id,
      editingWallId: wall.id,
      editingSectorName: wall.sectorName,
      editingCreatedAt: createdAt,
      editingRouteColor: HoldColor.orange,
      isExistingRoute: false,
    );
  }

  void markRouteSaved(RouteModel route) {
    state = state.copyWith(
      editingRouteId: route.id,
      editingRouteName: route.name,
      editingGym: route.gym,
      editingGymId: route.gymId,
      editingWallId: route.wallId,
      editingSectorName: route.sectorName,
      editingGrade: route.grade,
      editingDescription: route.description,
      editingCreatedAt: route.createdAt,
      editingRouteColor: route.routeColor,
      undoStack: const [],
      redoStack: const [],
      isExistingRoute: true,
    );
  }

  void changeMode(HoldType type) {
    state = state.copyWith(currentType: type);
  }

  void setEditorMode(EditorMode mode) {
    state = state.copyWith(editorMode: mode);
  }

  String? addHold(double x, double y) {
    if (state.selectedImage == null) return '먼저 사진을 선택해주세요.';

    final message = validateHoldTypeChange(null, state.currentType);
    if (message != null) return message;

    final newHold = HoldPoint(
      x: x,
      y: y,
      type: state.currentType,
      size: HoldPoint.defaultSize,
    );
    _saveHistory();
    state = state.copyWith(
      holds: [...state.holds, newHold],
      selectedHoldId: newHold.id,
    );

    return null;
  }

  String? updateHoldType(HoldPoint hold, HoldType type) {
    final message = validateHoldTypeChange(hold, type);
    if (message != null) return message;
    if (hold.type == type) return null;

    _saveHistory();
    hold.type = type;
    updateHold(recordHistory: false);
    return null;
  }

  String? validateHoldTypeChange(HoldPoint? hold, HoldType targetType) {
    if (hold?.type == targetType) return null;

    if (targetType == HoldType.start && _holdCount(HoldType.start) >= 2) {
      return startLimitMessage;
    }

    if (targetType == HoldType.top && _holdCount(HoldType.top) >= 1) {
      return topLimitMessage;
    }

    return null;
  }

  void removeHold(HoldPoint hold) {
    _saveHistory();
    state = state.copyWith(
      holds: state.holds.where((item) => item != hold).toList(),
      clearSelectedHold: state.selectedHoldId == hold.id,
    );
  }

  void selectHold(HoldPoint hold) {
    state = state.copyWith(selectedHoldId: hold.id);
  }

  void beginHoldMove() {
    _saveHistory();
  }

  void moveHold(HoldPoint hold, double dx, double dy) {
    hold.x += dx;
    hold.y += dy;
    state = state.copyWith(holds: [...state.holds]);
  }

  void updateHold({bool recordHistory = true}) {
    if (recordHistory) _saveHistory();
    state = state.copyWith(holds: [...state.holds]);
  }

  void undo() {
    if (!state.canUndo) return;

    final undoStack = [...state.undoStack];
    final previous = undoStack.removeLast();
    state = state.copyWith(
      holds: _cloneHolds(previous),
      undoStack: undoStack,
      redoStack: [...state.redoStack, _cloneHolds(state.holds)],
      clearSelectedHold: true,
    );
  }

  void redo() {
    if (!state.canRedo) return;

    final redoStack = [...state.redoStack];
    final next = redoStack.removeLast();
    state = state.copyWith(
      holds: _cloneHolds(next),
      undoStack: [...state.undoStack, _cloneHolds(state.holds)],
      redoStack: redoStack,
      clearSelectedHold: true,
    );
  }

  void undoHold() {
    undo();
  }

  void clearHolds() {
    if (state.holds.isEmpty) return;
    _saveHistory();
    state = state.copyWith(holds: const [], clearSelectedHold: true);
  }

  Future<void> detectHoldsAI() async {
    final image = state.selectedImage;
    if (image == null || state.isDetecting) return;

    state = state.copyWith(isDetecting: true);
    try {
      final holds = await _visionService.detectHoldsAI(image.path);
      _saveHistory();
      state = state.copyWith(
        holds: holds,
        currentType: HoldType.normal,
        clearSelectedHold: true,
      );
    } finally {
      state = state.copyWith(isDetecting: false);
    }
  }

  String? validateRoute() {
    return null;
  }

  HoldColor defaultRouteColor() {
    if (state.editingRouteColor != HoldColor.unknown) {
      return state.editingRouteColor;
    }

    for (final hold in state.holds) {
      if (hold.color != HoldColor.unknown) return hold.color;
    }

    return HoldColor.orange;
  }

  int _holdCount(HoldType type) {
    return state.holds.where((hold) => hold.type == type).length;
  }

  void _saveHistory() {
    state = state.copyWith(
      undoStack: [...state.undoStack, _cloneHolds(state.holds)],
      redoStack: const [],
    );
  }

  List<HoldPoint> _cloneHolds(List<HoldPoint> holds) {
    return holds.map((hold) => hold.clone()).toList();
  }

  File? _imageFileFor(String primaryPath, [String? fallbackPath]) {
    final path = primaryPath.trim().isNotEmpty
        ? primaryPath.trim()
        : fallbackPath?.trim();
    if (path == null || path.isEmpty) return null;
    return File(path);
  }
}
