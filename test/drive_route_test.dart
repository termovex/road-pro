import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:road_pro/drive_route.dart';

void main() {
  final fixture = <String, dynamic>{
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
  };
  final route = DriveRoute.fromOsrm(fixture);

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
  test('Offline cache accepts same target and rejects unrelated route', () async {
    final folder = await Directory.systemTemp.createTemp('roadpro_route_test');
    try {
      DriveRoute.cacheFile = File('${folder.path}/route.json');
      DriveRoute.cacheEnabled = true;
      await DriveRoute.cacheFile!.writeAsString(jsonEncode({
        'created': DateTime.now().toIso8601String(), 'lat': .001, 'lng': .001,
        'response': fixture,
      }));
      final saved = await DriveRoute.cached(const LatLng(0, 0), const LatLng(.001, .001));
      expect(saved?.fromCache, true);
      expect(await DriveRoute.cached(const LatLng(1, 1), const LatLng(.001, .001)), isNull);
      expect(await DriveRoute.cached(const LatLng(0, 0), const LatLng(1, 1)), isNull);
      await DriveRoute.clearCache();
      expect(await DriveRoute.cacheFile!.exists(), false);
    } finally {
      DriveRoute.cacheEnabled = false;
      DriveRoute.cacheFile = null;
      await folder.delete(recursive: true);
    }
  });
}
