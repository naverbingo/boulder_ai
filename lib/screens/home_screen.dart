import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dialogs/hold_edit_dialog.dart';
import '../dialogs/save_route_dialog.dart';
import '../models/hold.dart';
import '../models/route_model.dart';
import '../services/route_service.dart';
import '../viewmodels/editor_provider.dart';
import '../widgets/hold_marker.dart';
import '../widgets/mode_button.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void showRoutesBottomSheet(BuildContext context) {
    final routes = RouteService.instance.getRoutes();

    showModalBottomSheet(
      context: context,
      builder: (context) {
        if (routes.isEmpty) {
          return const SizedBox(
            height: 200,
            child: Center(
              child: Text("저장된 루트가 없습니다.", style: TextStyle(fontSize: 18)),
            ),
          );
        }

        return ListView.builder(
          itemCount: routes.length,
          itemBuilder: (context, index) {
            final route = routes[index];

            return ListTile(
              leading: const Icon(Icons.terrain),
              title: Text(route.name),
              subtitle: Text("${route.gym} · ${route.grade}"),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  RouteService.instance.deleteRoute(route.id);
                  Navigator.pop(context);
                  showMessage(context, "루트가 삭제되었습니다.");
                },
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editorState = ref.watch(editorProvider);
    final editor = ref.read(editorProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Boulder AI"),
        centerTitle: true,
        actions: [
          IconButton(onPressed: editor.undoHold, icon: const Icon(Icons.undo)),
          IconButton(
            onPressed: editor.clearHolds,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ModeButton(
                  title: "START",
                  type: HoldType.start,
                  selected: editorState.currentType,
                  onTap: () => editor.changeMode(HoldType.start),
                ),
                ModeButton(
                  title: "NORMAL",
                  type: HoldType.normal,
                  selected: editorState.currentType,
                  onTap: () => editor.changeMode(HoldType.normal),
                ),
                ModeButton(
                  title: "TOP",
                  type: HoldType.top,
                  selected: editorState.currentType,
                  onTap: () => editor.changeMode(HoldType.top),
                ),
              ],
            ),

            const SizedBox(height: 20),

            Expanded(
              child: Center(
                child: editorState.selectedImage == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.terrain, size: 120, color: Colors.orange),
                          SizedBox(height: 20),
                          Text(
                            "클라이밍 벽 사진을 선택해주세요",
                            style: TextStyle(fontSize: 18),
                          ),
                        ],
                      )
                    : GestureDetector(
                        onTapDown: (details) {
                          final message = editor.addHold(
                            details.localPosition.dx,
                            details.localPosition.dy,
                          );

                          if (message != null) {
                            showMessage(context, message);
                          }
                        },
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.file(
                                editorState.selectedImage!,
                                fit: BoxFit.contain,
                              ),
                            ),
                            ...editorState.holds.asMap().entries.map((entry) {
                              final index = entry.key;
                              final hold = entry.value;

                              return HoldMarker(
                                hold: hold,
                                index: index,
                                onTap: () => showHoldEditDialog(
                                  context: context,
                                  hold: hold,
                                  onChanged: editor.updateHold,
                                  onDelete: () => editor.removeHold(hold),
                                ),
                                onDragUpdate: (details) {
                                  editor.moveHold(
                                    hold,
                                    details.delta.dx,
                                    details.delta.dy,
                                  );
                                },
                                onLongPress: () {
                                  editor.removeHold(hold);
                                },
                              );
                            }),
                          ],
                        ),
                      ),
              ),
            ),

            Text(
              "등록된 홀드: ${editorState.holds.length}개",
              style: const TextStyle(fontSize: 16),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: editor.takePhoto,
                icon: const Icon(Icons.camera_alt),
                label: const Text("사진 촬영"),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: OutlinedButton.icon(
                onPressed: editor.selectImage,
                icon: const Icon(Icons.photo),
                label: const Text("앨범에서 선택"),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: () {
                  if (editorState.selectedImage == null) {
                    showMessage(context, "먼저 사진을 선택해주세요.");
                    return;
                  }

                  editor.detectHoldsMock();
                  showMessage(context, "AI 홀드 인식 샘플이 생성되었습니다.");
                },
                icon: const Icon(Icons.auto_awesome),
                label: const Text("AI 홀드 인식"),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final message = editor.validateRoute();

                  if (message != null) {
                    showMessage(context, message);
                    return;
                  }

                  final data = await showSaveRouteDialog(context);

                  if (data == null) return;

                  final route = ClimbingRoute(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: data["name"] ?? "Untitled",
                    gym: data["gym"] ?? "",
                    grade: data["grade"] ?? "",
                    imagePath: editorState.selectedImage!.path,
                    createdAt: DateTime.now(),
                    holds: editorState.holds,
                  );

                  RouteService.instance.saveRoute(route);

                  showMessage(context, "루트가 저장되었습니다.");
                },
                icon: const Icon(Icons.save),
                label: const Text("루트 저장"),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: OutlinedButton.icon(
                onPressed: () {
                  showRoutesBottomSheet(context);
                },
                icon: const Icon(Icons.folder),
                label: const Text("내 루트 보기"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
