import 'package:flutter/material.dart';
import '../models/hold.dart';
import 'hold_size_dialog.dart';

Future<void> showHoldEditDialog({
  required BuildContext context,
  required HoldPoint hold,
  required VoidCallback onChanged,
  required VoidCallback onDelete,
}) async {
  await showModalBottomSheet(
    context: context,
    builder: (context) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "홀드 #${hold.id} 편집",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),

            ListTile(
              leading: const Icon(Icons.flag, color: Colors.green),
              title: const Text("START로 변경"),
              onTap: () {
                hold.type = HoldType.start;
                onChanged();
                Navigator.pop(context);
              },
            ),

            ListTile(
              leading: const Icon(Icons.circle, color: Colors.orange),
              title: const Text("NORMAL로 변경"),
              onTap: () {
                hold.type = HoldType.normal;
                onChanged();
                Navigator.pop(context);
              },
            ),

            ListTile(
              leading: const Icon(Icons.flag, color: Colors.red),
              title: const Text("TOP으로 변경"),
              onTap: () {
                hold.type = HoldType.top;
                onChanged();
                Navigator.pop(context);
              },
            ),

            ListTile(
              leading: const Icon(Icons.photo_size_select_large),
              title: const Text("크기 조절"),
              onTap: () {
                Navigator.pop(context);
                showHoldSizeDialog(
                  context: context,
                  hold: hold,
                  onChanged: onChanged,
                );
              },
            ),

            ListTile(
              leading: const Icon(Icons.delete, color: Colors.black),
              title: const Text("삭제"),
              onTap: () {
                onDelete();
                Navigator.pop(context);
              },
            ),
          ],
        ),
      );
    },
  );
}
