import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class DriveStep {
  final double at;
  final String action;
  final String road;
  final String modifier;
  final String type;
  const DriveStep(this.at, this.action, this.road, this.modifier, this.type);
  String get instruction => road.isEmpty ? action : '$action, $road';
}

class DriveMatch {
  final double distance;
  final double progress;
  const DriveMatch(this.distance, this.progress);
}

double driveDistance(LatLng a, LatLng b) {
  const rad = pi / 180;
  final dLat = (b.latitude - a.latitude) * rad;
  final dLon = (b.longitude - a.longitude) * rad;
  final h = pow(sin(dLat / 2), 2) +
      cos(a.latitude * rad) * cos(b.latitude * rad) * pow(sin(dLon / 2), 2);
  return 6371000 * 2 * asin(sqrt(h.clamp(0.0, 1.0)));
}

class DriveRoute {
  final List<LatLng> points;
  final List<double> cumulative;
  final List<DriveStep> steps;
  final double distance;
  final double duration;
  DriveRoute._(this.points, this.cumulative, this.steps, this.distance, this.duration);
  double get length => cumulative.last;

  static Future<DriveRoute> fetch(LatLng start, LatLng target) async {
    final uri = Uri.https('router.project-osrm.org',
      '/route/v1/driving/${start.longitude},${start.latitude};${target.longitude},${target.latitude}',
      {'overview': 'full', 'geometries': 'geojson', 'steps': 'true'});
    final response = await http.get(uri, headers: {'User-Agent': 'ROAD-PRO/0.5'})
      .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) throw Exception('Rota servisi yanıt vermedi.');
    return DriveRoute.fromOsrm(jsonDecode(response.body) as Map<String, dynamic>);
  }

  factory DriveRoute.fromOsrm(Map<String, dynamic> body) {
    if (body['code'] != 'Ok') throw Exception('Sürüş rotası bulunamadı.');
    final route = (body['routes'] as List).first as Map;
    final coordinates = route['geometry']['coordinates'] as List;
    final points = coordinates.map((coord) =>
      LatLng((coord[1] as num).toDouble(), (coord[0] as num).toDouble())).toList();
    if (points.length < 2) throw Exception('Sürüş rotası çok kısa.');
    final cumulative = <double>[0];
    for (var i = 1; i < points.length; i++) {
      cumulative.add(cumulative.last + driveDistance(points[i - 1], points[i]));
    }
    final distance = (route['distance'] as num).toDouble();
    final duration = (route['duration'] as num).toDouble();
    final ratio = distance > 0 ? cumulative.last / distance : 1.0;
    var travelled = 0.0;
    final steps = <DriveStep>[];
    for (final leg in route['legs'] as List) {
      for (final step in leg['steps'] as List) {
        final m = step['maneuver'] as Map;
        final type = m['type']?.toString() ?? '';
        final modifier = m['modifier']?.toString() ?? '';
        final road = step['name']?.toString() ?? '';
        final direction = modifier.contains('left') ? 'sola' :
            modifier.contains('right') ? 'sağa' : '';
        String action;
        switch (type) {
          case 'depart': action = 'Yola çık'; break;
          case 'arrive': action = 'Hedefe ulaş'; break;
          case 'roundabout':
          case 'rotary':
          case 'roundabout turn':
            final exit = m['exit'];
            action = exit is num ? 'Kavşakta ${exit.toInt()}. çıkışı kullan' : 'Göbekli kavşaktan ilerle';
            break;
          case 'merge': action = 'Yola katıl'; break;
          case 'fork': action = direction.isEmpty ? 'Yol ayrımından devam et' : '$direction ayrıl'; break;
          case 'on ramp':
          case 'off ramp': action = direction.isEmpty ? 'Bağlantı yoluna gir' : '$direction bağlantı yoluna gir'; break;
          default:
            if (modifier == 'uturn') { action = 'U dönüşü yap'; }
            else if (modifier.contains('slight')) { action = 'Hafif $direction ilerle'; }
            else if (modifier.contains('sharp')) { action = 'Keskin $direction dön'; }
            else if (direction.isNotEmpty) { action = '${direction[0].toUpperCase()}${direction.substring(1)} dön'; }
            else { action = 'Düz devam et'; }
        }
        steps.add(DriveStep((travelled * ratio).clamp(0.0, cumulative.last).toDouble(),
          action, road, modifier, type));
        travelled += (step['distance'] as num?)?.toDouble() ?? 0;
      }
    }
    if (steps.isEmpty || steps.last.type != 'arrive') {
      steps.add(DriveStep(cumulative.last, 'Hedefe ulaş', '', '', 'arrive'));
    }
    return DriveRoute._(List.unmodifiable(points), List.unmodifiable(cumulative),
      List.unmodifiable(steps), distance, duration);
  }

  /// Projects the GPS fix onto line segments, not just route vertices.
  /// A local progress window avoids jumping ahead at intersecting roads.
  DriveMatch match(LatLng fix, {double? previous}) {
    const meters = 111195.0;
    final lonScale = meters * cos(fix.latitude * pi / 180);
    var best = double.infinity;
    var bestProgress = previous ?? 0.0;
    for (var i = 1; i < points.length; i++) {
      if (previous != null &&
          (cumulative[i] < previous - 120 || cumulative[i - 1] > previous + 1500)) {
        continue;
      }
      final a = points[i - 1], b = points[i];
      final ax = (a.longitude - fix.longitude) * lonScale, ay = (a.latitude - fix.latitude) * meters;
      final bx = (b.longitude - fix.longitude) * lonScale, by = (b.latitude - fix.latitude) * meters;
      final dx = bx - ax, dy = by - ay;
      final denom = dx * dx + dy * dy;
      final t = denom == 0 ? 0.0 : (-(ax * dx + ay * dy) / denom).clamp(0.0, 1.0).toDouble();
      final d = sqrt(pow(ax + dx * t, 2) + pow(ay + dy * t, 2));
      if (d < best) {
        best = d;
        bestProgress = cumulative[i - 1] + t * (cumulative[i] - cumulative[i - 1]);
      }
    }
    return DriveMatch(best, bestProgress);
  }

  int nextStep(double progress) {
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].type != 'depart' && (steps[i].at >= progress - 12 || steps[i].type == 'arrive')) return i;
    }
    return steps.length - 1;
  }
}
