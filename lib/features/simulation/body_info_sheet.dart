import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../viewmodels/user_profile_provider.dart';

Future<void> showBodyInfoSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => UncontrolledProviderScope(
      container: ProviderScope.containerOf(context),
      child: const BodyInfoSheet(),
    ),
  );
}

class BodyInfoSheet extends ConsumerStatefulWidget {
  const BodyInfoSheet({super.key});

  @override
  ConsumerState<BodyInfoSheet> createState() => _BodyInfoSheetState();
}

class _BodyInfoSheetState extends ConsumerState<BodyInfoSheet> {
  late final TextEditingController _heightController;
  late final TextEditingController _armController;
  late final TextEditingController _legController;
  late final TextEditingController _boltSpacingController;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider);
    _heightController = TextEditingController(text: _format(profile.heightCm));
    _armController = TextEditingController(text: _format(profile.armSpanCm));
    _legController = TextEditingController(text: _format(profile.legLengthCm));
    _boltSpacingController = TextEditingController(
      text: _format(profile.boltHoleSpacingCm),
    );
  }

  @override
  void dispose() {
    _heightController.dispose();
    _armController.dispose();
    _legController.dispose();
    _boltSpacingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xFF151920),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4B5563),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                '내정보 입력',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '시뮬레이션 도달 범위 계산에 사용할 테스트용 신체 정보입니다.',
                style: TextStyle(color: Color(0xFF9AA3AF), height: 1.35),
              ),
              const SizedBox(height: 18),
              _NumberField(controller: _heightController, label: '키 (cm)'),
              const SizedBox(height: 10),
              _NumberField(controller: _armController, label: '팔 길이/윙스팬 (cm)'),
              const SizedBox(height: 10),
              _NumberField(controller: _legController, label: '다리 길이 (cm)'),
              const SizedBox(height: 10),
              _NumberField(
                controller: _boltSpacingController,
                label: '볼트 구멍 간격(cm)',
              ),
              const SizedBox(height: 8),
              const Text(
                '벽의 볼트 구멍 간격을 기준으로 팔/다리 도달 범위를 보정합니다. 일반적으로 약 20cm로 가정합니다.',
                style: TextStyle(
                  color: Color(0xFF9AA3AF),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE9EDF5),
                    foregroundColor: const Color(0xFF111318),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('저장'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _save() {
    final height = double.tryParse(_heightController.text.trim());
    final arm = double.tryParse(_armController.text.trim());
    final leg = double.tryParse(_legController.text.trim());
    final boltSpacingText = _boltSpacingController.text.trim();
    final boltSpacing = boltSpacingText.isEmpty
        ? 20.0
        : double.tryParse(boltSpacingText);

    if (height == null || arm == null || leg == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('키, 팔 길이, 다리 길이를 입력해 주세요.')));
      return;
    }
    if (boltSpacing == null || boltSpacing <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('볼트 구멍 간격은 0보다 큰 숫자로 입력해 주세요.')),
      );
      return;
    }

    ref
        .read(userProfileProvider.notifier)
        .updateBodyInfo(
          heightCm: height,
          armSpanCm: arm,
          legLengthCm: leg,
          boltHoleSpacingCm: boltSpacing,
        );
    Navigator.of(context).pop();
  }

  String _format(double? value) {
    if (value == null) return '';
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toStringAsFixed(1);
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    );
  }
}
