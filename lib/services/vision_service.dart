import '../models/hold.dart';

class VisionService {
  Future<List<HoldPoint>> detectHolds(String imagePath) async {
    await Future.delayed(const Duration(seconds: 1));

    return [
      HoldPoint(x: 80, y: 120, type: HoldType.start, size: 10),
      HoldPoint(x: 130, y: 120, type: HoldType.start, size: 10),
      HoldPoint(x: 100, y: 200, type: HoldType.normal, size: 10),
      HoldPoint(x: 180, y: 260, type: HoldType.normal, size: 10),
      HoldPoint(x: 240, y: 180, type: HoldType.normal, size: 10),
      HoldPoint(x: 260, y: 80, type: HoldType.top, size: 10),
    ];
  }
}
