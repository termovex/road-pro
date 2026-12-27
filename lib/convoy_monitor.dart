import 'dart:math';
import 'package:latlong2/latlong.dart';
import 'drive_route.dart';

class ConvoyVehicle {
  final String id;
  final String name;
  final int order;
  final LatLng point;
  final DateTime updatedAt;
  const ConvoyVehicle(this.id, this.name, this.order, this.point, this.updatedAt);
}

/// A straight-line GPS separation between neighboring live convoy members.
class ConvoyDistanceLink {
  final ConvoyVehicle from;
  final ConvoyVehicle to;
  const ConvoyDistanceLink(this.from, this.to);

  double get meters => driveDistance(from.point, to.point);
  LatLng get midpoint {
    final a = from.point;
    final b = to.point;
    final longitudeDelta = (b.longitude - a.longitude + 540) % 360 - 180;
    return LatLng((a.latitude + b.latitude) / 2,
      (a.longitude + longitudeDelta / 2 + 540) % 360 - 180);
  }
  String get label {
    final distance = meters;
    return distance < 1000 ? '${distance.round()} m'
        : '${(distance / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
  }
}

List<ConvoyDistanceLink> convoyDistanceLinks(Iterable<ConvoyVehicle> vehicles, DateTime now) {
  final live = <String, ConvoyVehicle>{};
  for (final vehicle in vehicles) {
    final age = now.difference(vehicle.updatedAt);
    final point = vehicle.point;
    if (age > const Duration(seconds: 35) || !point.latitude.isFinite || !point.longitude.isFinite ||
        point.latitude.abs() > 90 || point.longitude.abs() > 180) {
      continue;
    }
    final previous = live[vehicle.id];
    if (previous == null || vehicle.updatedAt.isAfter(previous.updatedAt)) {
      live[vehicle.id] = vehicle;
    }
  }
  final ordered = live.values.toList()..sort((a, b) {
    final order = a.order.compareTo(b.order);
    return order != 0 ? order : a.id.compareTo(b.id);
  });
  return [for (var i = 1; i < ordered.length; i++) ConvoyDistanceLink(ordered[i - 1], ordered[i])];
}

class ConvoySnapshot {
  final String role;
  final double? nearest;
  final int active;
  final List<String> stale;
  final Map<String, String> roles;
  const ConvoySnapshot(this.role, this.nearest, this.active, this.stale, this.roles);
}

ConvoySnapshot convoySnapshot(ConvoyVehicle self, Iterable<ConvoyVehicle> peers, DateTime now) {
  bool fresh(ConvoyVehicle v) => now.difference(v.updatedAt) <= const Duration(seconds: 35);
  final members = [if (fresh(self)) self, ...peers.where(fresh)]
    ..sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });
  final roles = <String, String>{};
  for (var i = 0; i < members.length; i++) {
    roles[members[i].id] = i == 0 ? 'LİDER' : i == members.length - 1 ? 'ARTÇI' : 'SÜRÜCÜ';
  }
  double? nearest;
  if (fresh(self)) {
    for (final peer in members.where((v) => v.id != self.id)) {
      final distance = driveDistance(self.point, peer.point);
      nearest = nearest == null ? distance : min(nearest, distance);
    }
  }
  return ConvoySnapshot(roles[self.id] ?? 'BEKLENİYOR', nearest, members.length,
    peers.where((v) => !fresh(v)).map((v) => v.name).toList(), roles);
}

/// Hysteresis and dwell times deliberately ignore momentary GPS fluctuations.
class ConvoyAlertMonitor {
  DateTime? _farSince, _stopSince;
  bool _farSent = false, _stopSent = false, _hasMoved = false;

  List<String> update({required DateTime now, required bool driving,
    required double? nearest, required double limit, required double? speed}) {
    if (!driving || speed == null || !speed.isFinite) {
      reset();
      return [];
    }
    final alerts = <String>[];
    if (nearest == null || nearest < limit * .8) {
      _farSince = null;
      _farSent = false;
    } else if (nearest >= limit) {
      _farSince ??= now;
      if (!_farSent && now.difference(_farSince!) >= const Duration(seconds: 15)) {
        _farSent = true;
        alerts.add('MESAFE');
      }
    } else {
      _farSince = null;
    }
    if (speed >= 3) {
      _hasMoved = true;
      _stopSince = null;
      _stopSent = false;
    } else if (speed <= .8 && _hasMoved) {
      _stopSince ??= now;
      if (!_stopSent && now.difference(_stopSince!) >= const Duration(seconds: 90)) {
        _stopSent = true;
        alerts.add('DURDU');
      }
    } else {
      _stopSince = null;
    }
    return alerts;
  }

  void reset() {
    _farSince = null;
    _stopSince = null;
    _farSent = false;
    _stopSent = false;
    _hasMoved = false;
  }
}
