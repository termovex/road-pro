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
  test('Distance links follow convoy order and use meters or kilometers', () {
    final now = DateTime(2026);
    final a = ConvoyVehicle('a', 'ALFA', 1, const LatLng(41, 29), now);
    final b = ConvoyVehicle('b', 'BRAVO', 2, const LatLng(41, 29.001), now);
    final c = ConvoyVehicle('c', 'CHARLIE', 3, const LatLng(41, 29.101), now);
    final links = convoyDistanceLinks([c, a, b], now);
    expect(links.length, 2);
    expect(links.first.from.id, 'a');
    expect(links.first.to.id, 'b');
    expect(links.first.meters, closeTo(84, 2));
    expect(links.first.label, endsWith(' m'));
    expect(links.last.label, endsWith(' km'));
    expect(links.first.midpoint.longitude, closeTo(29.0005, .000001));
  });
  test('Offline or stale positions do not produce distance lines', () {
    final now = DateTime(2026);
    final a = ConvoyVehicle('a', 'ALFA', 1, const LatLng(41, 29), now);
    final b = ConvoyVehicle('b', 'BRAVO', 2, const LatLng(41, 29.001), now);
    expect(convoyDistanceLinks([a, b], now), hasLength(1));
    expect(convoyDistanceLinks([a], now), isEmpty);
    expect(convoyDistanceLinks([a, b], now.add(const Duration(seconds: 36))), isEmpty);
    final moved = ConvoyVehicle('b', 'BRAVO', 2, const LatLng(41, 29.002), now.add(const Duration(seconds: 1)));
    final updated = convoyDistanceLinks([a, b, moved], now.add(const Duration(seconds: 1)));
    expect(updated, hasLength(1));
    expect(updated.first.meters, closeTo(168, 3));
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
