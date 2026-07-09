import 'package:flutter/material.dart';

import '../models/ai_analysis.dart';

Future<void> showAiAnalysisSheet({
  required BuildContext context,
  required AiAnalysisViewData data,
  required Future<AiAnalysisViewData> Function() onReanalyze,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF171A1F),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      return _AiAnalysisSheetContent(
        initialData: data,
        onReanalyze: onReanalyze,
      );
    },
  );
}

class _AiAnalysisSheetContent extends StatefulWidget {
  const _AiAnalysisSheetContent({
    required this.initialData,
    required this.onReanalyze,
  });

  final AiAnalysisViewData initialData;
  final Future<AiAnalysisViewData> Function() onReanalyze;

  @override
  State<_AiAnalysisSheetContent> createState() =>
      _AiAnalysisSheetContentState();
}

class _AiAnalysisSheetContentState extends State<_AiAnalysisSheetContent> {
  late AiAnalysisViewData _data;
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    _data = widget.initialData;
  }

  Future<void> _reanalyze() async {
    if (_isAnalyzing) return;

    setState(() => _isAnalyzing = true);
    try {
      final data = await widget.onReanalyze();
      if (!mounted) return;
      setState(() => _data = data);
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _data.result;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFFE9EDF5)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '도전루트 테스트 분석',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              '현재는 실제 AI API와 연결되지 않은 테스트 분석입니다.\n저장된 도전루트 데이터 기준으로 임시 분석 결과를 보여줍니다.',
              style: TextStyle(
                color: Color(0xFF9AA3AF),
                fontSize: 12,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isAnalyzing ? null : _reanalyze,
                icon: _isAnalyzing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                label: Text(_isAnalyzing ? '분석 중...' : '다시 분석'),
              ),
            ),
            const SizedBox(height: 18),
            _AnalysisCard(
              title: '예상 난이도',
              body: result.estimatedGrade,
              icon: Icons.speed_outlined,
            ),
            _AnalysisCard(
              title: '도전루트 요약',
              body: result.summary,
              icon: Icons.subject,
            ),
            _AnalysisCard(
              title: '크럭스 힌트',
              body: result.cruxHint,
              icon: Icons.flash_on_outlined,
            ),
            _AnalysisCard(
              title: '리치/동선 힌트',
              body: result.reachHint,
              icon: Icons.open_with,
            ),
            _AnalysisCard(
              title: '밸런스 힌트',
              body: result.balanceHint,
              icon: Icons.balance_outlined,
            ),
            _AnalysisCard(
              title: '풋워크 힌트',
              body: result.footworkHint,
              icon: Icons.directions_walk,
            ),
            _WarningCard(warnings: result.warnings),
            const SizedBox(height: 10),
            _AnalysisDataSection(request: _data.request),
            const SizedBox(height: 10),
            _PromptPreviewSection(prompt: _data.prompt),
          ],
        ),
      ),
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF20242C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFD5DAE3), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  body,
                  style: const TextStyle(
                    color: Color(0xFFD5DAE3),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final hasWarnings = warnings.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hasWarnings
            ? Colors.amber.withValues(alpha: 0.14)
            : const Color(0xFF20242C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasWarnings ? Colors.amberAccent : const Color(0xFF303744),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasWarnings ? Icons.warning_amber_rounded : Icons.check_circle,
            color: hasWarnings ? Colors.amberAccent : Colors.greenAccent,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '경고 사항',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                if (hasWarnings)
                  ...warnings.map(
                    (warning) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '- $warning',
                        style: const TextStyle(color: Color(0xFFFFECB3)),
                      ),
                    ),
                  )
                else
                  const Text(
                    '현재 감지된 경고가 없습니다.',
                    style: TextStyle(color: Color(0xFFD5DAE3)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisDataSection extends StatelessWidget {
  const _AnalysisDataSection({required this.request});

  final AiAnalysisRequest request;

  @override
  Widget build(BuildContext context) {
    return _ExpandablePanel(
      title: '분석 기준 데이터',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _DataChip('Holds', request.holdCount.toString()),
          _DataChip('START/TOP', '${request.startCount}/${request.topCount}'),
          _DataChip('Hand', request.handHoldCount.toString()),
          _DataChip('Foot', request.footHoldCount.toString()),
          _DataChip('Match', request.matchHoldCount.toString()),
          _DataChip(
            'Avg size',
            request.averageHoldSize == 0
                ? '-'
                : request.averageHoldSize.toStringAsFixed(1),
          ),
        ],
      ),
    );
  }
}

class _PromptPreviewSection extends StatelessWidget {
  const _PromptPreviewSection({required this.prompt});

  final String prompt;

  @override
  Widget build(BuildContext context) {
    return _ExpandablePanel(
      title: '프롬프트 미리보기',
      child: SelectableText(
        prompt,
        style: const TextStyle(
          color: Color(0xFFD5DAE3),
          fontSize: 12,
          height: 1.35,
        ),
      ),
    );
  }
}

class _ExpandablePanel extends StatelessWidget {
  const _ExpandablePanel({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        collapsedBackgroundColor: const Color(0xFF20242C),
        backgroundColor: const Color(0xFF20242C),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF303744)),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF303744)),
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        children: [Align(alignment: Alignment.centerLeft, child: child)],
      ),
    );
  }
}

class _DataChip extends StatelessWidget {
  const _DataChip(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF252A32),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF3A414C)),
      ),
      child: Text(
        '$label $value',
        style: const TextStyle(
          color: Color(0xFFD5DAE3),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
