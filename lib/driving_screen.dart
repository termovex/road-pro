import 'dart:async';
import 'dart:math';
// Material API is retained for compatibility with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'drive_route.dart';
import 'convoy_monitor.dart';
import 'hold_to_talk.dart';
import 'offline_maps.dart';
import 'roadpro_location.dart';

class DrivingScreen extends StatefulWidget {
  final DriveRoute route;
  final LatLng target;
  final String targetName;
  final ValueNotifier<bool> nightMap;
  final VoidCallback onToggleMapTheme;
  final bool voiceEnabled;
  final Listenable peerUpdates;
  final Listenable targetUpdates;
  final bool Function() targetChanged;
  final List<Marker> Function() peerMarkers;
  final List<ConvoyVehicle> Function(Position?) convoyVehicles;
  final ValueChanged<DriveRoute> onReroute;
  final Future<void> Function() onDeviation;
  final Future<void> Function() onArrival;
  final ValueNotifier<bool> radioReady;
  final ValueNotifier<bool> transmitting;
  final ValueNotifier<String> connectionStatus;
  final ValueNotifier<String> convoyStatus;
  final ValueNotifier<String> convoyAlert;
  final bool backgroundLocation;
  final ValueChanged<bool> onTalk;
  final ValueChanged<String> onNotice;
  final VoidCallback onSpeechStart;
  final VoidCallback onSpeechEnd;
  const DrivingScreen({super.key, required this.route, required this.target,
    required this.targetName, required this.nightMap, required this.onToggleMapTheme, required this.voiceEnabled,
    required this.peerUpdates, required this.targetUpdates, required this.targetChanged,
    required this.peerMarkers, required this.convoyVehicles, required this.onReroute,
    required this.onDeviation, required this.onArrival, required this.radioReady,
    required this.transmitting, required this.connectionStatus, required this.convoyStatus, required this.convoyAlert,
    required this.backgroundLocation, required this.onTalk,
    required this.onNotice, required this.onSpeechStart, required this.onSpeechEnd});
  @override
  State<DrivingScreen> createState() => _DrivingScreenState();
}

class _DrivingScreenState extends State<DrivingScreen> with SingleTickerProviderStateMixin {
  static const accent = Color(0xFFFFD400);
  static const panel = Color(0xFF171717);
  final _map = MapController();
  final _tts = FlutterTts();
  late final AnimationController _cameraAnimation;
  late DriveRoute _route;
  StreamSubscription<Position>? _gps;
  Timer? _watchdog;
  Position? _fix;
  DateTime? _lastFixAt;
  DateTime? _offSince;
  DateTime? _lastReroute;
  int _offCount = 0;
  double? _progress;
  double _heading = 0, _width = 400;
  LatLng? _cameraStart, _cameraEnd;
  double _startZoom = 16, _endZoom = 16, _startRotation = 0, _rotationDiff = 0;
  bool _mapReady = false, _follow = true, _headingUp = true;
  bool _rerouting = false, _offRoute = false, _deviationSent = false, _arrived = false;
  bool _voiceReady = false, _startingGps = false, _speechBusy = false;
  late bool _voice;
  bool _targetSpeechPending = false;
  String? _gpsError, _routeError;
  final Set<String> _spoken = {};
  bool get _fresh => _lastFixAt != null &&
    DateTime.now().difference(_lastFixAt!) < const Duration(seconds: 15);
  bool get _accurate => _fix != null && _fix!.accuracy.isFinite && _fix!.accuracy <= 35;
  bool get _guidanceReady => _fresh && _accurate && _progress != null && !_offRoute && !_rerouting;

  @override
  void initState() {
    super.initState();
    _route = widget.route;
    _voice = widget.voiceEnabled;
    _cameraAnimation = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))
      ..addListener(_animateCamera);
    widget.nightMap.addListener(_refresh);
    widget.peerUpdates.addListener(_refresh);
    widget.targetUpdates.addListener(_onTargetUpdate);
    widget.radioReady.addListener(_refresh);
    widget.transmitting.addListener(_refresh);
    widget.connectionStatus.addListener(_onConnectionChanged);
    widget.convoyAlert.addListener(_onConvoyAlert);
    widget.convoyStatus.addListener(_refresh);
    OfflineMaps.revision.addListener(_refresh);
    _watchdog = Timer.periodic(const Duration(seconds: 3), (_) {
      _refresh();
      _announceTargetIfReady();
    });
    _targetSpeechPending = widget.targetChanged();
    unawaited(_configureVoice());
    unawaited(_startGps());
  }

  void _refresh() { if (mounted) setState(() {}); }

  void _onTargetUpdate() {
    _targetSpeechPending = widget.targetChanged();
    _refresh();
    _announceTargetIfReady();
  }

  void _announceTargetIfReady() {
    if (!_targetSpeechPending || !_voiceReady || _speechBusy || !mounted) return;
    _targetSpeechPending = false;
    if (_voice && widget.targetChanged()) {
      unawaited(_say('Konvoy lideri yeni bir hedef gönderdi.'));
    }
  }

  void _onConnectionChanged() {
    _refresh();
    if (widget.connectionStatus.value == 'YENİDEN BAĞLANIYOR') {
      unawaited(_say('Konvoy bağlantısı kesildi. Yeniden bağlanılıyor.'));
    }
  }

  void _onConvoyAlert() {
    final alert = widget.convoyAlert.value;
    if (alert.isNotEmpty) unawaited(_say(alert));
    _refresh();
  }

  Future<void> _configureVoice() async {
    try {
      await _tts.setLanguage('tr-TR');
      await _tts.setSpeechRate(.46);
      await _tts.setPitch(1.12);
      await _tts.awaitSpeakCompletion(true);
      try {
        final dynamic voices = await _tts.getVoices;
        if (voices is List) {
          for (final v in voices.whereType<Map>()) {
            final locale = (v['locale'] ?? '').toString().toLowerCase();
            final description = '${v['name']} ${v['gender']}'.toLowerCase();
            if (locale.startsWith('tr') && v['name'] != null &&
                (description.contains('female') || description.contains('woman'))) {
              await _tts.setVoice({'name': v['name'].toString(), 'locale': v['locale'].toString()});
              break;
            }
          }
        }
      } catch (_) { /* default Turkish voice */ }
      if (mounted) {
        _voiceReady = true;
        _announceTargetIfReady();
      }
    } catch (_) { /* visual guidance remains available */ }
  }

  Future<void> _say(String text) async {
    if (!mounted || !_voice || !_voiceReady || _speechBusy) return;
    _speechBusy = true;
    widget.onSpeechStart();
    try {
      await _tts.speak(text).timeout(const Duration(seconds: 20));
    } catch (_) {
      // Keep navigation visual if TTS is interrupted.
    } finally {
      _speechBusy = false;
      widget.onSpeechEnd();
      _announceTargetIfReady();
    }
  }

  Future<void> _startGps() async {
    if (_startingGps) return;
    setState(() { _startingGps = true; _gpsError = null; });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Konum izni gerekli. Cihaz ayarlarından izin verin.');
      }
      if (!await Geolocator.isLocationServiceEnabled()) throw Exception('GPS hizmetini açın.');
      await _gps?.cancel();
      if (!mounted) return;
      _gps = Geolocator.getPositionStream(locationSettings: roadProLocationSettings(background: widget.backgroundLocation, navigation: true)).listen(_onFix, onError: (Object error) {
        if (mounted) setState(() => _gpsError = 'GPS bağlantısı kesildi. Tekrar deneyin.');
      });
      // A fresh initial fix lets stationary drivers start the route as well.
      final initial = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation, timeLimit: Duration(seconds: 15)));
      if (mounted && (_fix == null || initial.timestamp.isAfter(_fix!.timestamp))) _onFix(initial);
    } catch (e) {
      if (mounted && _fix == null) setState(() => _gpsError = 'Konum alınamadı: $e');
    } finally {
      if (mounted) setState(() => _startingGps = false);
    }
  }

  void _onFix(Position p) {
    if (!mounted || DateTime.now().difference(p.timestamp) > const Duration(seconds: 15)) return;
    if (_fix != null && !p.timestamp.isAfter(_fix!.timestamp)) return;
    final point = LatLng(p.latitude, p.longitude);
    final prior = _fix;
    if (!_fresh) { _offCount = 0; _offSince = null; }
    _fix = p;
    _lastFixAt = DateTime.now();
    _gpsError = null;
    if (_accurate) {
      if (p.speed >= 1.5 && p.heading.isFinite && p.heading >= 0 &&
          (p.headingAccuracy <= 45 || p.headingAccuracy == 0)) {
        _heading = p.heading % 360;
      } else if (prior != null && p.speed >= 1.5 &&
          driveDistance(LatLng(prior.latitude, prior.longitude), point) >= 8) {
        _heading = Geolocator.bearingBetween(prior.latitude, prior.longitude, p.latitude, p.longitude);
      }
      if (!_arrived && !_rerouting) _updateGuidance(point, p);
    } else {
      _offCount = 0; _offSince = null;
    }
    setState(() {});
    if (_follow && _accurate) _focusCamera();
  }

  void _updateGuidance(LatLng point, Position p) {
    var match = _route.match(point, previous: _progress);
    // Reacquire after a prolonged GPS interruption without mistaking a nearby crossing for progress.
    if (match.distance > 1500) match = _route.match(point);
    final threshold = max(45.0, p.accuracy * 2);
    if (match.distance > threshold) {
      _offSince ??= DateTime.now();
      _offCount++;
      _offRoute = true;
      if (_offCount >= 3 && DateTime.now().difference(_offSince!) >= const Duration(seconds: 4)) {
        if (!_deviationSent) {
          _deviationSent = true;
          unawaited(widget.onDeviation());
          unawaited(_say('Rotadan ayrıldınız. Yeni rota hesaplanıyor.'));
        }
        if (_lastReroute == null || DateTime.now().difference(_lastReroute!) > const Duration(seconds: 20)) {
          unawaited(_reroute(point));
        }
      }
      return;
    }
    _offRoute = false; _offCount = 0; _offSince = null; _deviationSent = false; _routeError = null;
    _progress = match.progress;
    final remaining = max(0.0, _route.length - match.progress);
    if (remaining <= 35 && driveDistance(point, _route.points.last) <= 45) {
      _arrived = true;
      unawaited(widget.onArrival());
      unawaited(_say('Hedefinize ulaştınız.'));
      return;
    }
    final index = _route.nextStep(match.progress);
    final step = _route.steps[index];
    final meters = max(0.0, step.at - match.progress);
    if (!_voice || !_voiceReady || step.type == 'depart') return;
    final int? thresholdVoice = meters <= 45 ? 45 : meters <= 150 ? 150 : meters <= 500 ? 500 : null;
    if (thresholdVoice != null && _spoken.add('$index:$thresholdVoice')) {
      // Mark farther thresholds as handled if GPS first arrives close to a maneuver.
      for (final t in [45, 150, 500]) {
        if (t > thresholdVoice) _spoken.add('$index:$t');
      }
      final distance = max(10, (meters / 10).round() * 10);
      unawaited(_say('$distance metre sonra, ${step.instruction}.'));
    }
  }

  Future<void> _reroute(LatLng point) async {
    if (_rerouting || _arrived || !mounted) return;
    setState(() { _rerouting = true; _routeError = null; });
    _lastReroute = DateTime.now();
    try {
      final revised = await DriveRoute.fetch(point, widget.target, allowCache: false);
      if (!mounted) return;
      setState(() {
        _route = revised; _progress = null; _spoken.clear();
        _offRoute = false; _offCount = 0; _offSince = null;
      });
      widget.onReroute(revised);
      unawaited(_say('Yeni rota hazır.'));
    } catch (_) {
      if (mounted) setState(() => _routeError = 'Yeni rota alınamadı. Bağlantıyı kontrol edin.');
    } finally {
      if (mounted) setState(() => _rerouting = false);
    }
  }

  double _zoomFor(LatLng p) {
    final metersPerPixelAtZero = 156543.03392 * cos(p.latitude * pi / 180).abs();
    return (log(metersPerPixelAtZero * _width / 400) / ln2).clamp(2.0, 19.0).toDouble();
  }

  void _focusCamera({bool instant = false}) {
    if (!_mapReady || !_follow || _fix == null) return;
    final p = LatLng(_fix!.latitude, _fix!.longitude);
    final angle = _headingUp ? -_heading : 0.0;
    final zoom = _zoomFor(p);
    _cameraAnimation.stop();
    if (instant) {
      _map.moveAndRotate(p, zoom, angle);
      return;
    }
    final camera = _map.camera;
    _cameraStart = camera.center; _cameraEnd = p;
    _startZoom = camera.zoom; _endZoom = zoom;
    _startRotation = camera.rotation;
    _rotationDiff = (angle - _startRotation + 540) % 360 - 180;
    _cameraAnimation.forward(from: 0);
  }

  void _animateCamera() {
    if (!_mapReady || !_follow || _cameraStart == null || _cameraEnd == null) return;
    final t = Curves.easeOutCubic.transform(_cameraAnimation.value);
    final a = _cameraStart!, b = _cameraEnd!;
    final deltaLon = (b.longitude - a.longitude + 540) % 360 - 180;
    _map.moveAndRotate(LatLng(a.latitude + (b.latitude - a.latitude) * t, a.longitude + deltaLon * t),
      _startZoom + (_endZoom - _startZoom) * t, _startRotation + _rotationDiff * t);
  }

  void _manualMap() {
    if (!_follow) return;
    _cameraAnimation.stop();
    setState(() => _follow = false);
  }

  String _distance(double meters) => meters < 1000
      ? '${meters.round()} m' : '${(meters / 1000).toStringAsFixed(1)} km';

  IconData _turnIcon(DriveStep step) {
    if (step.type == 'arrive') return Icons.flag;
    if (step.modifier.contains('left')) return Icons.turn_left;
    if (step.modifier.contains('right')) return Icons.turn_right;
    return Icons.straight;
  }

  Widget _guidance() {
    final progress = _progress;
    final step = progress == null ? null : _route.steps[_route.nextStep(progress)];
    final valid = _guidanceReady && !_arrived;
    final message = _arrived ? 'Hedefe ulaştınız' : _rerouting ? 'Yeni rota hesaplanıyor…' :
      _routeError ?? (_gpsError ?? (!_fresh ? 'GPS konumu bekleniyor…' : !_accurate
        ? 'GPS doğruluğu düşük' : _offRoute ? 'Rota dışında · konum doğrulanıyor'
        : step?.instruction ?? 'Rotaya doğru ilerleyin'));
    return Container(
      color: panel, padding: const EdgeInsets.fromLTRB(12, 5, 12, 7),
      child: Row(children: [
        Icon(_arrived ? Icons.flag : valid && step != null ? _turnIcon(step) : Icons.navigation, color: accent, size: 36),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (valid && step != null) Text(_distance(max(0.0, step.at - progress!)),
              style: const TextStyle(color: accent, fontSize: 26, fontWeight: FontWeight.w900)),
          Text(message, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
        ])),
        if (_gpsError != null) IconButton(onPressed: _startingGps ? null : _startGps,
            icon: const Icon(Icons.refresh, color: accent), tooltip: 'GPS tekrar dene'),
          if (_routeError != null && _fresh && _accurate && !_rerouting)
            IconButton(onPressed: () => _reroute(LatLng(_fix!.latitude, _fix!.longitude)),
              icon: const Icon(Icons.refresh, color: accent), tooltip: 'Rotayı tekrar hesapla'),
      ]),
    );
  }

  Widget _tiles() {
    final tiles = TileLayer(key: ValueKey('driving-tiles-${OfflineMaps.revision.value}'),
      urlTemplate: OfflineMaps.url, tileProvider: OfflineMaps.enabled ? FileTileProvider() : null,
      userAgentPackageName: 'com.roadpro.app', maxZoom: 19);
    if (!widget.nightMap.value) return tiles;
    return ColorFiltered(colorFilter: const ColorFilter.matrix([
      .34, 0, 0, 0, 0, 0, .38, 0, 0, 0, 0, 0, .52, 0, 10, 0, 0, 0, 1, 0,
    ]), child: tiles);
  }

  Widget _noticeButton(String label, String status, IconData icon, Color color) {
    return Expanded(child: SizedBox(height: 60, child: FilledButton(
      onPressed: widget.radioReady.value ? () => widget.onNotice(status) : null,
      style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 22),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, child: Text(label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900))),
      ]),
    )));
  }

  Widget _radioControls() {
    final enabled = widget.radioReady.value;
    final transmitting = widget.transmitting.value;
    return Container(color: panel, padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.circle, size: 9, color: enabled ? Colors.greenAccent : Colors.orangeAccent),
          const SizedBox(width: 6),
          Expanded(child: Text(widget.connectionStatus.value, maxLines: 1,
            overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11,
              color: enabled ? Colors.greenAccent : Colors.orangeAccent, fontWeight: FontWeight.w800))),
          if (transmitting) const Text('MİKROFON AÇIK', style: TextStyle(color: accent,
            fontSize: 11, fontWeight: FontWeight.w900)),
        ]),
        if (enabled) Padding(padding: const EdgeInsets.only(top: 3),
          child: Text(widget.convoyStatus.value, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
              color: widget.convoyStatus.value.contains('MESAFE') || widget.convoyStatus.value.contains('konum yok') ? Colors.orangeAccent : Colors.white70))),
        const SizedBox(height: 5),
        Row(children: [
          Expanded(flex: 2, child: RoadProHoldToTalk(
            enabled: enabled,
            onHold: widget.onTalk,
            child: Container(height: 60, decoration: BoxDecoration(
              color: enabled ? (transmitting ? Colors.greenAccent : accent) : Colors.grey.shade700,
              borderRadius: BorderRadius.circular(9)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.mic, color: enabled ? Colors.black : Colors.white70, size: 26),
                FittedBox(fit: BoxFit.scaleDown, child: Text(transmitting ? 'KONUŞUYORSUN' : 'BAS KONUŞ',
                  style: TextStyle(color: enabled ? Colors.black : Colors.white70, fontSize: 11,
                    fontWeight: FontWeight.w900))),
              ]),
            ),
          )),
          const SizedBox(width: 4),
          _noticeButton('BENZİN', 'BENZİN', Icons.local_gas_station, const Color(0xFFD99A12)),
          const SizedBox(width: 4),
          _noticeButton('YEMEK', 'YEMEK', Icons.restaurant, const Color(0xFF238451)),
          const SizedBox(width: 4),
          _noticeButton('MOLA', 'MOLA', Icons.coffee, const Color(0xFF287BC2)),
          const SizedBox(width: 4),
          _noticeButton('SESLİ UYARI', 'ACİL', Icons.volume_up, const Color(0xFFD32F2F)),
        ]),
      ]),
    );
  }

  String _estimatedArrival(double remaining) {
    if (_arrived) return 'Varış tamamlandı';
    if (!_guidanceReady || _route.length <= 0 || !_route.duration.isFinite) return 'Tahmini varış hesaplanıyor';
    final minutes = max(0, (_route.duration * remaining / _route.length / 60).ceil());
    final eta = DateTime.now().add(Duration(minutes: minutes));
    final time = '${eta.hour.toString().padLeft(2, '0')}:${eta.minute.toString().padLeft(2, '0')}';
    return 'Tahmini $minutes dk • Varış $time';
  }

  @override
  Widget build(BuildContext context) {
    final point = _fix == null ? _route.points.first : LatLng(_fix!.latitude, _fix!.longitude);
    final remaining = _progress == null ? _route.length : max(0.0, _route.length - _progress!);
    final links = convoyDistanceLinks(widget.convoyVehicles(_fresh && _accurate ? _fix : null), DateTime.now());
    final linkColor = widget.nightMap.value ? const Color(0xFF80DEEA) : const Color(0xFF00796B);
    return Scaffold(
      backgroundColor: const Color(0xFF090909),
      appBar: AppBar(backgroundColor: panel, toolbarHeight: 48, titleSpacing: 0,
        title: const Text('SÜRÜŞ MODU', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: widget.onToggleMapTheme,
            icon: Icon(widget.nightMap.value ? Icons.light_mode : Icons.dark_mode, size: 18),
            label: Text(widget.nightMap.value ? 'GÜNDÜZ' : 'GECE', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
            style: TextButton.styleFrom(foregroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 4)),
          ),
          IconButton(tooltip: _voice ? 'Sesi kapat' : 'Sesi aç',
            onPressed: () { setState(() => _voice = !_voice); if (!_voice) unawaited(_tts.stop()); },
            icon: Icon(_voice ? Icons.volume_up : Icons.volume_off, color: accent)),
          IconButton(tooltip: _headingUp ? 'Kuzey yukarı' : 'Sürüş yönü yukarı',
            onPressed: () { setState(() => _headingUp = !_headingUp); if (_follow) _focusCamera(); },
            icon: Icon(_headingUp ? Icons.navigation : Icons.explore, color: accent)),
        ]),
      body: SafeArea(child: Column(children: [
        _guidance(),
        if (widget.targetChanged())
          Container(color: const Color(0xFF784900), padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              const Expanded(child: Text('Konvoy lideri yeni bir hedef gönderdi.',
                style: TextStyle(color: Colors.white, fontSize: 12))),
              FilledButton(onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF15803D), foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8)),
                child: const Text('YENİ ROTA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            ])),
        Expanded(child: LayoutBuilder(builder: (context, constraints) {
          final widthChanged = (_width - constraints.maxWidth).abs() > 10;
          _width = constraints.maxWidth;
          if (widthChanged && _mapReady && _follow) {
            WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _focusCamera(); });
          }
          return Stack(children: [
            FlutterMap(mapController: _map,
              options: MapOptions(initialCenter: point, initialZoom: _zoomFor(point), maxZoom: 19,
                onMapReady: () { _mapReady = true; _focusCamera(instant: true); },
                onPositionChanged: (_, hasGesture) { if (hasGesture) _manualMap(); }),
              children: [
                _tiles(),
                PolylineLayer(polylines: [
                  Polyline(points: _route.points, color: const Color(0xFF164BA3), strokeWidth: 13),
                  Polyline(points: _route.points, color: const Color(0xFF2585FF), strokeWidth: 7),
                ]),
                if (links.isNotEmpty) PolylineLayer(polylines: [
                  for (final link in links) Polyline(points: [link.from.point, link.to.point],
                    color: linkColor.withValues(alpha: .72), strokeWidth: 2.5),
                ]),
                MarkerLayer(markers: [
                  ...widget.peerMarkers(),
                  Marker(point: widget.target, width: 42, height: 42, rotate: true,
                    child: const Icon(Icons.location_on, size: 40, color: Colors.redAccent)),
                  if (_fix != null) Marker(point: point, width: 56, height: 56,
                    child: Transform.rotate(angle: _heading * pi / 180, child: Container(
                      decoration: BoxDecoration(color: const Color(0xFF161616), shape: BoxShape.circle,
                        border: Border.all(color: accent, width: 3)),
                      child: const Icon(Icons.navigation, color: accent, size: 38)))),
                ]),
                if (links.isNotEmpty) MarkerLayer(markers: [
                  for (var i = 0; i < links.length; i++) Marker(
                    point: links[i].midpoint, width: 90, height: 28, rotate: true,
                    child: IgnorePointer(child: Transform.translate(
                      offset: Offset(0, links[i].meters < 80 ? (i.isEven ? -26 : 26) : 0),
                      child: Center(child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xDE101B1E),
                          borderRadius: BorderRadius.circular(7), border: Border.all(color: linkColor.withValues(alpha: .8))),
                        child: Text(links[i].label, maxLines: 1, style: const TextStyle(color: Colors.white,
                          fontSize: 12, fontWeight: FontWeight.w800)))),
                    )),
                  ),
                ]),
              ]),
            Positioned(right: 12, bottom: 34, child: FilledButton.icon(
              onPressed: () { setState(() => _follow = true); _focusCamera(); },
              icon: Icon(_follow ? Icons.gps_fixed : Icons.my_location),
              label: Text(_follow ? 'TAKİP AÇIK' : 'TAKİBE DÖN'),
              style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black))),
            const Positioned(left: 6, bottom: 4, child: Text('© OpenStreetMap katkıcıları',
              style: TextStyle(color: Colors.white, backgroundColor: Colors.black87, fontSize: 10))),
          ]);
        })),
        Container(color: panel, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${widget.targetName}${_route.fromCache ? ' · Kayıtlı rota' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              Text(_arrived ? 'Varış tamamlandı' : _guidanceReady ? '${_distance(remaining)} kaldı' : 'Rota: ${_distance(_route.length)}',
                style: const TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w900)),
              if (!_arrived) Text(_estimatedArrival(remaining), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ])),
            if (_fresh && _accurate && _fix != null && _fix!.speed.isFinite) Text('${max(0, (_fix!.speed * 3.6).round())} km/sa',
              style: const TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(width: 8),
            IconButton(tooltip: 'Sürüş modunu bitir', onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.stop_circle, color: Colors.redAccent, size: 32)),
          ])),
        _radioControls(),
      ])),
    );
  }

  @override
  void dispose() {
    widget.nightMap.removeListener(_refresh);
    widget.peerUpdates.removeListener(_refresh);
    widget.targetUpdates.removeListener(_onTargetUpdate);
    widget.radioReady.removeListener(_refresh);
    widget.transmitting.removeListener(_refresh);
    widget.connectionStatus.removeListener(_onConnectionChanged);
    widget.convoyAlert.removeListener(_onConvoyAlert);
    widget.convoyStatus.removeListener(_refresh);
    OfflineMaps.revision.removeListener(_refresh);
    // Always release PTT when leaving the navigation screen.
    widget.onTalk(false);
    _watchdog?.cancel();
    _gps?.cancel();
    _cameraAnimation.dispose();
    unawaited(_tts.stop());
    super.dispose();
  }
}
