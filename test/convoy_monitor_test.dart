import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:road_pro/convoy_monitor.dart';

void main() {
  test('Fresh participants get deterministic leader and sweep roles', () {
    final now = DateTime(2026);
    final me = ConvoyVehicle('b', 'BRAVO', 2, const LatLng(41, 29), now);
    final leader = ConvoyVehicle('a', 'ALFA', 1, const LatLng(41, 29.001), now);
    final stale = ConvoyVehicle('c', 'CHARLIE', 3, const LatLng(41, 29.002), now.subtract(const Duration(seconds: 40)));
    final s = convoySnapshot(me, [leader, stale], now);
    expect(s.role, 'ARTÇI');
    expect(s.roles['a'], 'LİDER');
    expect(s.active, 2);
    expect(s.nearest, greaterThan(0));
    expect(s.stale, ['CHARLIE']);
  });
  test('Sustained separation and stop alert once until recovered', () {
    final m = ConvoyAlertMonitor();
    final start = DateTime(2026);
    List<String> at(int seconds, double distance, double speed) => m.update(
      now: start.add(Duration(seconds: seconds)), driving: true,
      nearest: distance, limit: 500, speed: speed);
    expect(at(0, 600, 5), isEmpty);
    expect(at(14, 600, 5), isEmpty);
    expect(at(15, 600, 5), ['MESAFE']);
    expect(at(20, 600, 0), isEmpty);
    expect(at(110, 600, 0), ['DURDU']);
    expect(at(120, 600, 0), isEmpty);
    expect(at(125, 100, 5), isEmpty);
    expect(at(130, 600, 5), isEmpty);
    expect(at(145, 600, 5), ['MESAFE']);
  });
}
