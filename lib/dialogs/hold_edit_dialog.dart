import 'package:flutter/material.dart';

import '../models/hold.dart';
import 'hold_size_dialog.dart';

Future<void> showHoldEditDialog({
  required BuildContext context,
  required HoldPoint hold,
  required String? Function(HoldType type) onTypeChanged,
  required VoidCallback onWillChange,
  required VoidCallback onChanged,
  required VoidCallback onDelete,
}) async {
  final parentContext = context;

  void showMessage(String message) {
    ScaffoldMessenger.of(
      parentContext,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  await showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF171A1F),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          void changeType(HoldType type) {
            final message = onTypeChanged(type);
            if (message != null) {
              showMessage(message);
              return;
            }

            setModalState(() {});
          }

          void updateProperty(VoidCallback update) {
            onWillChange();
            update();
            onChanged();
            setModalState(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '홀드 #${hold.id} 편집',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel('타입'),
                  const SizedBox(height: 10),
                  SegmentedButton<HoldType>(
                    style: _segmentedStyle(),
                    segments: const [
                      ButtonSegment(
                        value: HoldType.start,
                        label: Text('START'),
                      ),
                      ButtonSegment(
                        value: HoldType.normal,
                        label: Text('NORMAL'),
                      ),
                      ButtonSegment(value: HoldType.top, label: Text('TOP')),
                    ],
                    selected: {hold.type},
                    onSelectionChanged: (selection) =>
                        changeType(selection.first),
                  ),
                  const SizedBox(height: 22),
                  _HoldActionTile(
                    icon: Icons.photo_size_select_large,
                    title: '크기 조절',
                    subtitle: '${hold.size.toInt()}',
                    onTap: () {
                      showHoldSizeDialog(
                        context: parentContext,
                        hold: hold,
                        onChangeStart: onWillChange,
                        onChanged: () {
                          onChanged();
                          setModalState(() {});
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  _SectionLabel('도전루트 구분 색상'),
                  const SizedBox(height: 6),
                  const Text(
                    '같은 사진의 여러 도전루트를 색상으로 구분할 수 있어요.',
                    style: TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _paletteColors.map((color) {
                      final selected = hold.color == color;

                      return Tooltip(
                        message: _holdColorLabel(color),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => updateProperty(() {
                            hold.color = color;
                          }),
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
                              boxShadow: [
                                if (selected)
                                  BoxShadow(
                                    color: color.materialColor.withValues(
                                      alpha: 0.35,
                                    ),
                                    blurRadius: 14,
                                  ),
                              ],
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
                  const SizedBox(height: 24),
                  _HoldOptionSwitch(
                    title: '손 홀드',
                    subtitle: '손으로 잡을 수 있는 홀드',
                    value: hold.hand,
                    onChanged: (value) => updateProperty(() {
                      hold.hand = value;
                    }),
                  ),
                  _HoldOptionSwitch(
                    title: '발 홀드',
                    subtitle: '발로 디딜 수 있는 홀드',
                    value: hold.foot,
                    onChanged: (value) => updateProperty(() {
                      hold.foot = value;
                    }),
                  ),
                  _HoldOptionSwitch(
                    title: '양손 매치 가능',
                    subtitle: '한 홀드에 양손을 함께 올릴 수 있음',
                    value: hold.allowHandMatch,
                    onChanged: (value) => updateProperty(() {
                      hold.allowHandMatch = value;
                    }),
                  ),
                  _HoldOptionSwitch(
                    title: 'Foot match',
                    subtitle: 'Allow both feet on this hold.',
                    value: hold.allowFootMatch,
                    onChanged: (value) => updateProperty(() {
                      hold.allowFootMatch = value;
                    }),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent.shade100,
                        side: BorderSide(color: Colors.redAccent.shade100),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        onDelete();
                        Navigator.pop(sheetContext);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('삭제'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

const _paletteColors = [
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

ButtonStyle _segmentedStyle() {
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const Color(0xFFE9EDF5);
      }
      return const Color(0xFF242932);
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const Color(0xFF111318);
      }
      return const Color(0xFFD5DAE3);
    }),
    side: const WidgetStatePropertyAll(BorderSide(color: Color(0xFF3A414C))),
    shape: const WidgetStatePropertyAll(StadiumBorder()),
  );
}

Color _paletteBorderColor(HoldColor color, bool selected) {
  if (selected) return Colors.white;
  if (color == HoldColor.white) return Colors.blueGrey.shade500;
  if (color == HoldColor.black) return Colors.white70;
  return Colors.white24;
}

String _holdColorLabel(HoldColor color) {
  switch (color) {
    case HoldColor.yellow:
      return '노랑';
    case HoldColor.blue:
      return '파랑';
    case HoldColor.red:
      return '빨강';
    case HoldColor.green:
      return '초록';
    case HoldColor.purple:
      return '보라';
    case HoldColor.black:
      return '검정';
    case HoldColor.white:
      return '흰색';
    case HoldColor.orange:
      return '주황';
    case HoldColor.pink:
      return '분홍';
    case HoldColor.gray:
      return '회색';
    case HoldColor.unknown:
      return '기본';
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _HoldActionTile extends StatelessWidget {
  const _HoldActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF20242C),
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: Icon(icon, color: Colors.white70),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, style: const TextStyle(color: Color(0xFF9AA3AF))),
        trailing: const Icon(Icons.chevron_right, color: Colors.white54),
        onTap: onTap,
      ),
    );
  }
}

class _HoldOptionSwitch extends StatelessWidget {
  const _HoldOptionSwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeThumbColor: const Color(0xFFE9EDF5),
      activeTrackColor: const Color(0xFF5F6F89),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}
