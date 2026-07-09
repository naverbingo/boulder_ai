import 'package:flutter/material.dart';

import '../models/gym.dart';
import '../models/hold.dart';
import '../models/wall.dart';
import '../widgets/route_stats.dart';

class SaveRouteFormData {
  const SaveRouteFormData({
    required this.name,
    required this.grade,
    required this.description,
    required this.gym,
    required this.gymId,
    required this.wallId,
    required this.sectorName,
    required this.routeColor,
  });

  final String name;
  final String grade;
  final String description;
  final String gym;
  final String? gymId;
  final String? wallId;
  final String? sectorName;
  final HoldColor routeColor;
}

Future<SaveRouteFormData?> showSaveRouteDialog(
  BuildContext context, {
  String initialName = '',
  String initialGym = '',
  String initialGrade = '',
  String initialDescription = '',
  String? initialGymId,
  String? initialWallId,
  String? initialSectorName,
  HoldColor initialRouteColor = HoldColor.orange,
  List<HoldPoint> holds = const [],
  List<GymModel> gyms = const [],
  List<WallModel> walls = const [],
}) {
  return showModalBottomSheet<SaveRouteFormData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF171A1F),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => _SaveRouteSheet(
      initialName: initialName,
      initialGym: initialGym,
      initialGrade: initialGrade,
      initialDescription: initialDescription,
      initialGymId: initialGymId,
      initialWallId: initialWallId,
      initialSectorName: initialSectorName,
      initialRouteColor: initialRouteColor,
      holds: holds,
      gyms: gyms,
      walls: walls,
    ),
  );
}

class _SaveRouteSheet extends StatefulWidget {
  const _SaveRouteSheet({
    required this.initialName,
    required this.initialGym,
    required this.initialGrade,
    required this.initialDescription,
    required this.initialGymId,
    required this.initialWallId,
    required this.initialSectorName,
    required this.initialRouteColor,
    required this.holds,
    required this.gyms,
    required this.walls,
  });

  final String initialName;
  final String initialGym;
  final String initialGrade;
  final String initialDescription;
  final String? initialGymId;
  final String? initialWallId;
  final String? initialSectorName;
  final HoldColor initialRouteColor;
  final List<HoldPoint> holds;
  final List<GymModel> gyms;
  final List<WallModel> walls;

  @override
  State<_SaveRouteSheet> createState() => _SaveRouteSheetState();
}

class _SaveRouteSheetState extends State<_SaveRouteSheet> {
  static const _gradeOptions = [
    'V0',
    'V1',
    'V2',
    'V3',
    'V4',
    'V5',
    'V6',
    'V7',
    'V8+',
  ];
  static const _paletteColors = [
    HoldColor.yellow,
    HoldColor.blue,
    HoldColor.red,
    HoldColor.green,
    HoldColor.purple,
    HoldColor.black,
    HoldColor.white,
    HoldColor.orange,
    HoldColor.pink,
    HoldColor.gray,
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _gradeController;
  late final TextEditingController _descriptionController;
  String? _selectedGymId;
  String? _selectedWallId;
  late HoldColor _routeColor;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _gradeController = TextEditingController(text: widget.initialGrade);
    _descriptionController = TextEditingController(
      text: widget.initialDescription,
    );
    _selectedGymId = widget.gyms.any((gym) => gym.id == widget.initialGymId)
        ? widget.initialGymId
        : null;
    _selectedWallId =
        widget.walls.any((wall) => wall.id == widget.initialWallId)
        ? widget.initialWallId
        : null;
    _routeColor = widget.initialRouteColor == HoldColor.unknown
        ? HoldColor.orange
        : widget.initialRouteColor;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _gradeController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buttonColor = _routeColor.materialColor;
    final buttonTextColor =
        _routeColor == HoldColor.white || _routeColor == HoldColor.yellow
        ? Colors.black87
        : Colors.white;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '도전루트 저장',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              RouteSummaryPanel(
                name: _nameController.text,
                grade: _gradeController.text,
                stats: RouteHoldStats.fromHolds(widget.holds),
                color: _routeColor.materialColor,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _selectedGymId,
                decoration: const InputDecoration(labelText: '암장'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('미지정'),
                  ),
                  ...widget.gyms.map(
                    (gym) => DropdownMenuItem<String?>(
                      value: gym.id,
                      child: Text(gym.name),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedGymId = value;
                    if (_selectedWallId != null &&
                        !widget.walls.any(
                          (wall) =>
                              wall.id == _selectedWallId &&
                              wall.gymId == _selectedGymId,
                        )) {
                      _selectedWallId = null;
                    }
                  });
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _selectedWallId,
                decoration: const InputDecoration(labelText: '벽/섹터'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('미지정'),
                  ),
                  ...widget.walls
                      .where(
                        (wall) =>
                            _selectedGymId == null ||
                            wall.gymId == _selectedGymId,
                      )
                      .map(
                        (wall) => DropdownMenuItem<String?>(
                          value: wall.id,
                          child: Text(wall.displayName),
                        ),
                      ),
                ],
                onChanged: (value) => setState(() => _selectedWallId = value),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: '도전루트명'),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '도전루트명을 입력해주세요.';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _gradeController,
                decoration: const InputDecoration(labelText: '난이도 예: V3'),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '난이도를 입력해주세요.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _gradeOptions.map((grade) {
                  final selected =
                      _gradeController.text.trim().toUpperCase() ==
                      grade.toUpperCase();

                  return ChoiceChip(
                    label: Text(grade),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _gradeController.text = grade;
                        _gradeController.selection = TextSelection.collapsed(
                          offset: grade.length,
                        );
                      });
                    },
                    backgroundColor: const Color(0xFF252A32),
                    selectedColor: const Color(0xFFE9EDF5),
                    labelStyle: TextStyle(
                      color: selected
                          ? const Color(0xFF111318)
                          : const Color(0xFFD5DAE3),
                      fontWeight: FontWeight.w800,
                    ),
                    shape: const StadiumBorder(
                      side: BorderSide(color: Color(0xFF3A414C)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(labelText: '설명'),
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 20),
              const Text(
                '그레이드 색상',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _paletteColors.map((color) {
                  final selected = color == _routeColor;
                  return Tooltip(
                    message: _holdColorLabel(color),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() => _routeColor = color),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: color.materialColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _paletteBorderColor(color, selected),
                            width: selected ? 3 : 1.5,
                          ),
                        ),
                        child: selected
                            ? Icon(
                                Icons.check,
                                color:
                                    color == HoldColor.white ||
                                        color == HoldColor.yellow
                                    ? Colors.black87
                                    : Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: buttonColor,
                    foregroundColor: buttonTextColor,
                    shape: const StadiumBorder(),
                    elevation: 0,
                  ),
                  onPressed: () {
                    if (!_formKey.currentState!.validate()) return;

                    Navigator.pop(
                      context,
                      SaveRouteFormData(
                        name: _nameController.text.trim(),
                        grade: _gradeController.text.trim(),
                        description: _descriptionController.text.trim(),
                        gym: _selectedGymName(),
                        gymId: _selectedGymId,
                        wallId: _selectedWallId,
                        sectorName: _selectedWall()?.sectorName,
                        routeColor: _routeColor,
                      ),
                    );
                  },
                  child: const Text('저장'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  WallModel? _selectedWall() {
    for (final wall in widget.walls) {
      if (wall.id == _selectedWallId) return wall;
    }
    return null;
  }

  String _selectedGymName() {
    for (final gym in widget.gyms) {
      if (gym.id == _selectedGymId) return gym.name;
    }
    return widget.initialGym.trim();
  }
}

Color _paletteBorderColor(HoldColor color, bool selected) {
  if (selected) return Colors.white;
  if (color == HoldColor.white) return Colors.blueGrey.shade500;
  if (color == HoldColor.black) return Colors.white70;
  return Colors.white24;
}

String _holdColorLabel(HoldColor color) {
  return switch (color) {
    HoldColor.yellow => '노랑',
    HoldColor.blue => '파랑',
    HoldColor.red => '빨강',
    HoldColor.green => '초록',
    HoldColor.purple => '보라',
    HoldColor.black => '검정',
    HoldColor.white => '흰색',
    HoldColor.orange => '주황',
    HoldColor.pink => '분홍',
    HoldColor.gray => '회색',
    HoldColor.unknown => '기본',
  };
}
