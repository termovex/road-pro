import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:road_pro/drive_route.dart';

void main() {
  final route = DriveRoute.fromOsrm({
    'code': 'Ok',
    'routes': [{
      'distance': 222.39,
      'duration': 40,
      'geometry': {'coordinates': [[0, 0], [0.001, 0], [0.001, 0.001]]},
      'legs': [{
        'steps': [
          {'distance': 111.195, 'name': 'Birinci yol', 'maneuver': {'type': 'depart'}},
          {'distance': 111.195, 'name': 'İkinci yol', 'maneuver': {'type': 'turn', 'modifier': 'left'}},
          {'distance': 0, 'maneuver': {'type': 'arrive'}},
        ]
      }]
    }]
  });

  test('GPS noktası rota segmentine yansıtılır', () {
    final match = route.match(const LatLng(0, .0005));
    expect(match.distance, lessThan(1));
    expect(match.progress, closeTo(55.6, 1));
    expect(route.steps[route.nextStep(match.progress)].action, 'Sola dön');
  });

  test('Rota dışındaki mesafe ölçülür', () {
    final match = route.match(const LatLng(-.001, .0005));
    expect(match.distance, greaterThan(100));
  });

  test('Kavşak geçilince sıradaki adım varış olur', () {
    final match = route.match(const LatLng(.0005, .001));
    expect(match.progress, closeTo(166.8, 1));
    expect(route.steps[route.nextStep(match.progress)].type, 'arrive');
  });
}
