import '../models/ai_analysis.dart';
import '../models/route_model.dart';

class AiAnalysisService {
  Future<AiAnalysisViewData> analyzeRoute(RouteModel route) async {
    return analyzeRouteMock(route);
  }

  Future<AiAnalysisViewData> analyzeRouteMock(RouteModel route) async {
    final request = buildRequest(route);
    final prompt = buildPrompt(request);
    final result = _mockAnalyze(request);

    return AiAnalysisViewData(request: request, prompt: prompt, result: result);
  }

  AiAnalysisRequest buildRequest(RouteModel route) {
    return AiAnalysisRequest.fromRoute(route);
  }

  String buildPrompt(AiAnalysisRequest request) {
    final buffer = StringBuffer()
      ..writeln('너는 클라이밍 루트 분석 전문가다.')
      ..writeln('아래 루트 데이터를 바탕으로 실전적인 분석을 제공해라.')
      ..writeln()
      ..writeln('[루트 정보]')
      ..writeln('- routeId: ${request.routeId}')
      ..writeln('- 루트명: ${request.routeName}')
      ..writeln('- 난이도: ${request.grade}')
      ..writeln(
        '- 설명: ${request.description.isEmpty ? '없음' : request.description}',
      )
      ..writeln('- 홀드 수: ${request.holdCount}')
      ..writeln('- START 개수: ${request.startCount}')
      ..writeln('- TOP 개수: ${request.topCount}')
      ..writeln('- 손 홀드 개수: ${request.handHoldCount}')
      ..writeln('- 발 홀드 개수: ${request.footHoldCount}')
      ..writeln('- 양손 매치 가능 개수: ${request.matchHoldCount}')
      ..writeln()
      ..writeln('[홀드별 좌표, 타입, 크기, 색상]');

    if (request.holds.isEmpty) {
      buffer.writeln('- 홀드 없음');
    } else {
      for (final hold in request.holds) {
        buffer.writeln(
          '- id=${hold.id}, x=${hold.x.toStringAsFixed(1)}, '
          'y=${hold.y.toStringAsFixed(1)}, type=${hold.type}, '
          'size=${hold.size.toStringAsFixed(1)}, color=${hold.color}, '
          'hand=${hold.hand}, foot=${hold.foot}, match=${hold.match}',
        );
      }
    }

    buffer
      ..writeln()
      ..writeln('[분석해야 할 항목]')
      ..writeln('- 예상 난이도')
      ..writeln('- 루트 요약')
      ..writeln('- 크럭스 가능 구간')
      ..writeln('- 리치 부담')
      ..writeln('- 밸런스')
      ..writeln('- 풋워크')
      ..writeln('- 주의사항');

    return buffer.toString();
  }

  AiAnalysisResult _mockAnalyze(AiAnalysisRequest request) {
    final warnings = <String>[
      if (request.startCount == 0) 'START 홀드가 없습니다.',
      if (request.topCount == 0) 'TOP 홀드가 없습니다.',
      if (request.holdCount == 0) '분석할 홀드가 없습니다.',
    ];

    final averageSize = request.averageHoldSize;
    final summary = switch (request.holdCount) {
      0 => '아직 홀드가 없어 루트 성격을 판단하기 어렵습니다.',
      <= 5 => '짧고 압축적인 루트입니다. 초반부터 핵심 동작이 나올 가능성이 큽니다.',
      >= 12 => '홀드 수가 많은 지구력형 루트입니다. 페이스 조절과 휴식 지점 선택이 중요합니다.',
      _ => '적당한 길이의 루트입니다. 손 순서와 발 배치를 함께 정리하면 안정적으로 이어갈 수 있습니다.',
    };

    final startHint = switch (request.startCount) {
      0 => 'START가 없어 시작 자세를 별도로 정해야 합니다.',
      1 => 'START가 1개라 한 손 스타트 또는 보조 발 사용이 중요할 수 있습니다.',
      _ => 'START가 2개라 양손 스타트 가능성이 높습니다.',
    };

    final matchHint = request.matchHoldCount > 0
        ? '양손 매치 가능 홀드는 휴식 또는 방향 전환 지점으로 활용할 수 있습니다.'
        : '매치 가능한 홀드가 적어 손 순서를 미리 정하는 것이 좋습니다.';

    final sizeHint = averageSize == 0
        ? '홀드 크기 정보가 없어 손가락 부담을 판단하기 어렵습니다.'
        : averageSize < 26
        ? '평균 홀드 크기가 작아 손가락 부담이 커질 수 있습니다.'
        : averageSize > 48
        ? '평균 홀드 크기가 커서 파워 또는 밸런스형 움직임이 나올 수 있습니다.'
        : '홀드 크기는 중간 정도로, 자세 전환과 발 사용이 난이도를 좌우할 가능성이 큽니다.';

    final cruxHint = '$matchHint $sizeHint';

    final reachHint = request.holdCount <= 1
        ? '홀드 간 거리 정보가 부족해 리치 부담을 판단하기 어렵습니다.'
        : '좌표 분포상 큰 이동보다 연결 동작과 몸 방향 전환을 함께 봐야 합니다.';

    final balanceHint = request.handHoldCount > request.footHoldCount
        ? '손 홀드 비중이 높아 몸의 중심이 벽에서 멀어지지 않도록 관리해야 합니다.'
        : '손과 발 사용 지점이 비교적 균형 있어 안정적인 자세 전환을 기대할 수 있습니다.';

    final footworkHint = request.footHoldCount < request.handHoldCount / 2
        ? '발 홀드가 부족하고 손 홀드보다 많이 적어 풋워크 난이도가 올라가며 상체 부담이 커질 수 있습니다.'
        : request.footHoldCount == 0
        ? '발 홀드 정보가 없어 실제 등반에서는 임의의 발 위치를 찾아야 합니다.'
        : '발 홀드를 적극적으로 활용하면 손 힘 소모를 줄일 수 있습니다.';

    return AiAnalysisResult(
      estimatedGrade: request.grade,
      summary: '$summary $startHint',
      cruxHint: cruxHint,
      reachHint: reachHint,
      balanceHint: balanceHint,
      footworkHint: footworkHint,
      warnings: warnings,
    );
  }
}
