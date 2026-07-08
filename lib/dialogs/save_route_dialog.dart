import 'package:flutter/material.dart';

Future<Map<String, String>?> showSaveRouteDialog(BuildContext context) async {
  final nameController = TextEditingController();
  final gymController = TextEditingController();
  final gradeController = TextEditingController();

  return showModalBottomSheet<Map<String, String>>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "루트 저장",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: "루트 이름"),
            ),
            TextField(
              controller: gymController,
              decoration: const InputDecoration(labelText: "암장"),
            ),
            TextField(
              controller: gradeController,
              decoration: const InputDecoration(labelText: "난이도 예: V3"),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context, {
                    "name": nameController.text,
                    "gym": gymController.text,
                    "grade": gradeController.text,
                  });
                },
                child: const Text("저장"),
              ),
            ),
          ],
        ),
      );
    },
  );
}
