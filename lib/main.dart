// Flutter SDK uyumluluğu: material.dart bu projede doğru Flutter UI paketidir.
// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/services.dart';

const liveKitTokenServerId = 'roadpro-h8cs1q';
const defaultRoomName = 'road-pro-aile';

class RoadProPeer {
  final String name;
  final double latitude;
  final double longitude;
  final DateTime updatedAt;
  const RoadProPeer(this.name, this.latitude, this.longitude, this.updatedAt);
}

class RoadProRouteTarget {
  final String name;
  final double latitude;
  final double longitude;
  const RoadProRouteTarget(this.name, this.latitude, this.longitude);
}

class RoadProBus {
  static Room? room;
  static String myName = '';
  static Position? myPosition;
  static final ValueNotifier<Map<String, RoadProPeer>> peers = ValueNotifier({});
  static final ValueNotifier<RoadProRouteTarget?> routeTarget = ValueNotifier(null);
  static final ValueNotifier<int> resetSignal = ValueNotifier(0);
  static void clear() {
    room = null;
    myPosition = null;
    peers.value = {};
    routeTarget.value = null;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiveKitClient.initialize();
  runApp(const RoadProApp());
}

const yellow = Color(0xFFFFD400);
const bg = Color(0xFF090909);
const panel = Color(0xFF171717);
const muted = Color(0xFF9B9B9B);

class RoadProApp extends StatelessWidget {
  const RoadProApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ROAD PRO',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: bg,
          colorScheme: const ColorScheme.dark(
            primary: yellow,
            secondary: yellow,
            surface: panel,
          ),
          useMaterial3: true,
        ),
        home: const MainShell(),
      );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int tab = 0;
  final pages = const [
    RadioScreen(),
    MapScreen(),
    FriendsScreen(),
    GroupsScreen(),
    SettingsScreen(),
  ];
  final titles = const [
    'ROAD PRO',
    'CANLI HARİTA',
    'SÜRÜCÜLER',
    'GRUPLAR',
    'AYARLAR',
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Row(children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: yellow,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Text(
                'RP',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              titles[tab],
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
          ]),
          actions: tab == 0
              ? [
                  IconButton(
                    tooltip: 'Sıfırla',
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          backgroundColor: panel,
                          title: const Text('ROAD PRO sıfırlansın mı?'),
                          content: const Text('Telsiz bağlantısı kesilecek; geçici konum ve rota bilgileri temizlenecek.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('VAZGEÇ')),
                            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('SIFIRLA')),
                          ],
                        ),
                      );
                      if (ok == true) {
                        RoadProBus.resetSignal.value++;
                        RoadProBus.clear();
                      }
                    },
                    icon: const Icon(Icons.refresh, color: yellow),
                  ),
                  IconButton(
                    tooltip: 'Uygulamayı kapat',
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          backgroundColor: panel,
                          title: const Text('ROAD PRO kapatılsın mı?'),
                          content: const Text('Telsiz bağlantısı kapatılarak uygulamadan çıkılacak.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('VAZGEÇ')),
                            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('KAPAT')),
                          ],
                        ),
                      );
                      if (ok == true) {
                        RoadProBus.resetSignal.value++;
                        await Future<void>.delayed(const Duration(milliseconds: 300));
                        SystemNavigator.pop();
                      }
                    },
                    icon: const Icon(Icons.power_settings_new, color: Colors.redAccent),
                  ),
                ]
              : const [Padding(padding: EdgeInsets.all(16), child: Icon(Icons.wifi_off, color: muted))],
        ),
        body: IndexedStack(index: tab, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          backgroundColor: const Color(0xFF111111),
          indicatorColor: yellow.withValues(alpha: .18),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.radio_outlined),
              selectedIcon: Icon(Icons.radio, color: yellow),
              label: 'Telsiz',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map, color: yellow),
              label: 'Harita',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people, color: yellow),
              label: 'Sürücüler',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups, color: yellow),
              label: 'Gruplar',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings, color: yellow),
              label: 'Ayarlar',
            ),
          ],
        ),
      );
}


class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  Room? _room;
  bool _connecting = false;
  bool _connected = false;
  bool _talking = false;
  String _status = 'Bağlantı kurulmadı';
  final TextEditingController _nameController =
      TextEditingController(text: 'Surucu-1');
  final TextEditingController _groupController =
      TextEditingController(text: '58321');
  dynamic _roomListener;
  StreamSubscription<Position>? _positionSubscription;
  String get _roomName => 'roadpro-${_groupController.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '')}';

  @override
  void initState() {
    super.initState();
    RoadProBus.resetSignal.addListener(_handleResetSignal);
  }

  void _handleResetSignal() {
    if (_connected || _room != null) {
      _disconnect();
    }
  }

  Future<void> _connect() async {
    if (_connecting || _connected) return;
    setState(() {
      _connecting = true;
      _status = 'Ses sunucusuna bağlanılıyor...';
    });

    try {
      final enteredName = _nameController.text.trim();
      final participantName = enteredName.isEmpty
          ? 'ROAD PRO Kullanıcısı'
          : enteredName;
      final identityBase = enteredName.isEmpty
          ? 'surucu'
          : enteredName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '-');
      final participantIdentity =
          '$identityBase-${DateTime.now().millisecondsSinceEpoch}';

      final response = await http.post(
        Uri.parse('https://cloud-api.livekit.io/api/v2/sandbox/connection-details'),
        headers: {
          'X-Sandbox-ID': liveKitTokenServerId,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'room_name': _roomName,
          'participant_identity': participantIdentity,
          'participant_name': participantName,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Token sunucusu yanıtı: ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final serverUrl =
          (data['serverUrl'] ?? data['server_url'])?.toString();
      final token =
          (data['participantToken'] ?? data['participant_token'])?.toString();
      if (serverUrl == null || token == null) {
        throw Exception('Sunucu bağlantı bilgileri alınamadı.');
      }

      final room = Room();
      await room.connect(serverUrl, token);
      await room.localParticipant?.setMicrophoneEnabled(false);
      _roomListener = room.createListener()..on<DataReceivedEvent>(_onDataReceived);
      RoadProBus.room = room;
      RoadProBus.myName = _nameController.text.trim();
      await _startLocationSharing();

      if (!mounted) {
        await room.disconnect();
        return;
      }
      setState(() {
        _room = room;
        _connected = true;
        _connecting = false;
        _status = 'Bağlandı • Grup: ${_groupController.text.trim()}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _connected = false;
        _status = 'Bağlantı kurulamadı: ${e.toString()}';
      });
    }
  }

  void _onDataReceived(DataReceivedEvent event) {
    try {
      final data = jsonDecode(utf8.decode(event.data)) as Map<String, dynamic>;
      if (event.topic == 'roadpro-route') {
        RoadProBus.routeTarget.value = RoadProRouteTarget(
          data['name']?.toString() ?? 'Konvoy hedefi',
          (data['lat'] as num).toDouble(),
          (data['lng'] as num).toDouble(),
        );
        return;
      }
      if (event.topic != 'roadpro-location') return;
      final id = event.participant?.identity ?? data['id']?.toString() ?? 'unknown';
      if (id == _room?.localParticipant?.identity) return;
      final peer = RoadProPeer(
        data['name']?.toString() ?? id,
        (data['lat'] as num).toDouble(),
        (data['lng'] as num).toDouble(),
        DateTime.now(),
      );
      final updated = Map<String, RoadProPeer>.from(RoadProBus.peers.value)..[id] = peer;
      RoadProBus.peers.value = updated;
    } catch (_) {}
  }

  Future<void> _startLocationSharing() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      if (mounted) setState(() => _status = 'Bağlandı; konum izni verilmedi');
      return;
    }
    final settings = const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5);
    _positionSubscription?.cancel();
    _positionSubscription = Geolocator.getPositionStream(locationSettings: settings).listen((position) async {
      RoadProBus.myPosition = position;
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
      try {
        await RoadProBus.room?.localParticipant?.publishData(utf8.encode(jsonEncode({
          'name': RoadProBus.myName, 'lat': position.latitude, 'lng': position.longitude,
          'time': DateTime.now().toIso8601String(),
        })), reliable: false, topic: 'roadpro-location');
      } catch (_) {}
    });
    try {
      final current = await Geolocator.getCurrentPosition();
      RoadProBus.myPosition = current;
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
      await RoadProBus.room?.localParticipant?.publishData(utf8.encode(jsonEncode({
        'name': RoadProBus.myName, 'lat': current.latitude, 'lng': current.longitude,
        'time': DateTime.now().toIso8601String(),
      })), reliable: false, topic: 'roadpro-location');
    } catch (_) {}
  }

  Future<void> _disconnect() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _roomListener?.dispose();
    _roomListener = null;
    RoadProBus.clear();
    final room = _room;
    _room = null;
    if (_talking) {
      try { await room?.localParticipant?.setMicrophoneEnabled(false); } catch (_) {}
    }
    try { await room?.disconnect(); } catch (_) {}
    if (!mounted) return;
    setState(() {
      _connected = false;
      _talking = false;
      _status = 'Bağlantı kesildi';
    });
  }

  Future<void> _setTalking(bool value) async {
    if (!_connected || _room == null || _talking == value) return;
    try {
      await _room!.localParticipant?.setMicrophoneEnabled(value);
      if (!mounted) return;
      setState(() {
        _talking = value;
        _status = value ? 'Mikrofon açık • Konuşuyorsun' : 'Bağlandı • Dinlemede';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = 'Mikrofon açılamadı: $e');
    }
  }

  @override
  void dispose() {
    RoadProBus.resetSignal.removeListener(_handleResetSignal);
    _nameController.dispose();
    _groupController.dispose();
    _positionSubscription?.cancel();
    _roomListener?.dispose();
    RoadProBus.clear();
    _room?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Header('ROAD PRO TELSİZ KANALI'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: yellow.withValues(alpha: .4)),
            ),
            child: const Row(children: [
              Icon(Icons.groups, color: yellow, size: 32),
              SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Aile Grubu', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text(defaultRoomName, style: TextStyle(color: muted, fontSize: 11)),
                ],
              )),
              Icon(Icons.wifi_tethering, color: yellow),
            ]),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _groupController,
            enabled: !_connected && !_connecting,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, letterSpacing: 2),
            decoration: const InputDecoration(
              labelText: 'Konvoy grup kodu (iki telefonda aynı)',
              hintText: 'Örn. 58321',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.groups_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            enabled: !_connected && !_connecting,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Telsizde görünen adın',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _connecting ? null : (_connected ? _disconnect : _connect),
              style: FilledButton.styleFrom(
                backgroundColor: _connected ? Colors.red.shade700 : yellow,
                foregroundColor: _connected ? Colors.white : Colors.black,
                padding: const EdgeInsets.all(15),
              ),
              icon: Icon(_connected ? Icons.link_off : Icons.wifi),
              label: Text(
                _connecting ? 'BAĞLANIYOR...' : (_connected ? 'BAĞLANTIYI KES' : 'TELSİZE BAĞLAN'),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: Column(children: [
              Text(
                _talking ? 'KONUŞUYORSUN' : 'BASILI TUT VE KONUŞ',
                style: TextStyle(color: _talking ? yellow : Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2),
              ),
              const SizedBox(height: 20),
              Listener(
                onPointerDown: (_) => _setTalking(true),
                onPointerUp: (_) => _setTalking(false),
                onPointerCancel: (_) => _setTalking(false),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 205,
                  height: 205,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _connected ? yellow : Colors.grey.shade700,
                    border: Border.all(color: Colors.white24, width: 5),
                    boxShadow: [
                      BoxShadow(color: yellow.withValues(alpha: _talking ? .35 : .12), blurRadius: 25, spreadRadius: 3),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.mic, color: _connected ? Colors.black : Colors.white54, size: 58),
                      const SizedBox(height: 8),
                      Text(_talking ? 'KONUŞUYORSUN' : 'BAS-KONUŞ',
                        style: TextStyle(color: _connected ? Colors.black : Colors.white54, fontWeight: FontWeight.w900, fontSize: 16)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(_connected ? 'Konuşmak için düğmeye basılı tut' : 'Önce telsize bağlan',
                style: const TextStyle(color: muted, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 25),
          const Header('BAĞLANTI DURUMU'),
          const SizedBox(height: 10),
          InfoTile(Icons.wifi_tethering, 'LiveKit ses bağlantısı', _status, _connected ? 'Bağlı' : (_connecting ? 'Bağlanıyor' : 'Kapalı')),
          const InfoTile(Icons.lock_outline, 'Ses güvenliği', 'LiveKit aktarım şifrelemesi kullanılır; uygulama içi grup anahtarlı uçtan uca şifreleme henüz kurulmadı.', 'Geliştirme'),
          const SizedBox(height: 8),
          const Text(
            'Test sürümü: Geliştirme token sunucusu kullanılır. Bu sunucu üretim için güvenli değildir. Tek konuşmacı kilidi ve grup üyelik yetkilendirmesi henüz sunucu tarafında uygulanmamıştır.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 11, height: 1.4),
          ),
        ],
      );
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final TextEditingController _destinationController = TextEditingController();
  final FlutterTts _tts = FlutterTts();
  final MapController _mapController = MapController();
  bool _didInitialCenter = false;
  List<LatLng> _routePoints = [];
  List<String> _instructions = [];
  bool _routeLoading = false;
  String _routeStatus = 'Gideceğin yeri yazarak rota oluştur.';
  RoadProRouteTarget? _activeTarget;

  @override
  void initState() {
    super.initState();
    RoadProBus.routeTarget.addListener(_onTargetChanged);
    unawaited(_tts.setLanguage('tr-TR'));
    unawaited(_tts.setSpeechRate(0.48));
  }

  void _onTargetChanged() {
    final target = RoadProBus.routeTarget.value;
    if (target == null) {
      if (mounted) setState(() { _activeTarget = null; _routePoints = []; _instructions = []; });
      return;
    }
    if (_activeTarget?.latitude == target.latitude &&
        _activeTarget?.longitude == target.longitude) {
      return;
    }
    _activeTarget = target;
    _destinationController.text = target.name;
    unawaited(_buildRoute(target, announce: true));
  }

  Future<void> _searchAndCreateRoute() async {
    final query = _destinationController.text.trim();
    if (query.isEmpty) {
      setState(() => _routeStatus = 'Lütfen hedef konum yaz.');
      return;
    }
    setState(() { _routeLoading = true; _routeStatus = 'Hedef aranıyor...'; });
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': query, 'format': 'jsonv2', 'limit': '1',
      });
      final response = await http.get(uri, headers: {
        'User-Agent': 'ROAD-PRO-Android/0.5 (navigation test app)',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw Exception('Hedef arama servisi yanıt vermedi.');
      final results = jsonDecode(response.body) as List<dynamic>;
      if (results.isEmpty) throw Exception('Bu isimle hedef bulunamadı.');
      final item = results.first as Map<String, dynamic>;
      final target = RoadProRouteTarget(
        item['display_name']?.toString().split(',').take(2).join(',') ?? query,
        double.parse(item['lat'].toString()),
        double.parse(item['lon'].toString()),
      );
      RoadProBus.routeTarget.value = target;
      await RoadProBus.room?.localParticipant?.publishData(
        utf8.encode(jsonEncode({'name': target.name, 'lat': target.latitude, 'lng': target.longitude})),
        reliable: true,
        topic: 'roadpro-route',
      );
    } catch (e) {
      if (mounted) setState(() => _routeStatus = 'Rota oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _routeLoading = false);
    }
  }

  Future<void> _buildRoute(RoadProRouteTarget target, {required bool announce}) async {
    final position = RoadProBus.myPosition;
    if (position == null) {
      if (mounted) setState(() => _routeStatus = 'Önce Telsiz sekmesinden bağlanıp konum izni ver.');
      return;
    }
    if (mounted) setState(() { _routeLoading = true; _routeStatus = 'Sürüş rotası hesaplanıyor...'; });
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${position.longitude},${position.latitude};'
        '${target.longitude},${target.latitude}'
        '?overview=full&geometries=geojson&steps=true',
      );
      final response = await http.get(uri, headers: {'User-Agent': 'ROAD-PRO/0.5'})
          .timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) throw Exception('Rota servisi yanıt vermedi.');
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['code'] != 'Ok') throw Exception('Bu hedef için sürüş rotası bulunamadı.');
      final route = (body['routes'] as List).first as Map<String, dynamic>;
      final geometry = route['geometry']['coordinates'] as List;
      final points = geometry.map<LatLng>((coord) =>
          LatLng((coord[1] as num).toDouble(), (coord[0] as num).toDouble())).toList();
      final leg = (route['legs'] as List).first as Map<String, dynamic>;
      final steps = (leg['steps'] as List).map<String>((step) {
        final maneuver = step['maneuver'] as Map<String, dynamic>;
        final type = maneuver['type']?.toString() ?? '';
        final modifier = maneuver['modifier']?.toString() ?? '';
        final road = step['name']?.toString() ?? '';
        String action;
        if (type == 'depart') {
          action = 'Yola çık';
        } else if (type == 'arrive') {
          action = 'Hedefine ulaştın';
        } else if (type == 'turn') {
          action = modifier.contains('left') ? 'Sola dön' : modifier.contains('right') ? 'Sağa dön' : 'Dönüş yap';
        } else if (type == 'roundabout' || type == 'rotary') {
          action = 'Göbekli kavşaktan ilerle';
        } else if (type == 'merge') {
          action = 'Yola katıl';
        } else if (type == 'continue' || type == 'new name') {
          action = 'Düz devam et';
        } else {
          action = 'Yoluna devam et';
        }
        return road.isEmpty ? action : '$action, $road';
      }).toList();
      final km = ((route['distance'] as num).toDouble() / 1000).toStringAsFixed(1);
      final minutes = ((route['duration'] as num).toDouble() / 60).round();
      if (!mounted) return;
      setState(() {
        _routePoints = points;
        _instructions = steps;
        _routeStatus = '$km km • yaklaşık $minutes dakika • hedef: ${target.name}';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && points.length > 1) {
          _mapController.fitCamera(
            CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(points),
              padding: const EdgeInsets.all(42),
            ),
          );
        }
      });
      if (announce) {
        await _tts.speak('Rota oluşturuldu. Mesafe $km kilometre. Tahmini süre $minutes dakika. ${steps.isNotEmpty ? steps.first : 'Hedefe doğru ilerleyin.'}');
      }
    } catch (e) {
      if (mounted) setState(() => _routeStatus = 'Rota hesaplanamadı: $e');
    } finally {
      if (mounted) setState(() => _routeLoading = false);
    }
  }

  Future<void> _speakInstructions() async {
    if (_instructions.isEmpty) return;
    await _tts.speak(_instructions.take(8).join('. '));
  }

  void _selectMapTarget(LatLng point) {
    final target = RoadProRouteTarget('Haritadan seçilen hedef', point.latitude, point.longitude);
    _destinationController.text = target.name;
    RoadProBus.routeTarget.value = target;
    final participant = RoadProBus.room?.localParticipant;
    if (participant != null) {
      unawaited(participant.publishData(
        utf8.encode(jsonEncode({'name': target.name, 'lat': target.latitude, 'lng': target.longitude})),
        reliable: true,
        topic: 'roadpro-route',
      ));
    }
  }

  @override
  void dispose() {
    RoadProBus.routeTarget.removeListener(_onTargetChanged);
    _destinationController.dispose();
    unawaited(_tts.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, RoadProPeer>>(
    valueListenable: RoadProBus.peers,
    builder: (context, peers, _) {
      final me = RoadProBus.myPosition;
      final points = <LatLng>[];
      if (me != null) points.add(LatLng(me.latitude, me.longitude));
      for (final p in peers.values) { points.add(LatLng(p.latitude, p.longitude)); }
      final center = points.isNotEmpty ? points.first : const LatLng(39.0, 35.0);
      final markers = <Marker>[];
      if (me != null) {
        markers.add(Marker(point: LatLng(me.latitude, me.longitude), width: 90, height: 58, child: const _MapPin(label: 'BEN', color: yellow)));
      }
      for (final p in peers.values) {
        markers.add(Marker(point: LatLng(p.latitude, p.longitude), width: 110, height: 58, child: _MapPin(label: p.name, color: Colors.lightBlueAccent)));
      }
      final target = RoadProBus.routeTarget.value;
      if (target != null) {
        markers.add(Marker(point: LatLng(target.latitude, target.longitude), width: 110, height: 60, child: const _MapPin(label: 'HEDEF', color: Colors.redAccent)));
      }
      final vehicles = <_VehiclePosition>[];
      if (me != null) vehicles.add(_VehiclePosition('${RoadProBus.myName} (Ben)', me.latitude, me.longitude));
      for (final p in peers.values) { vehicles.add(_VehiclePosition(p.name, p.latitude, p.longitude)); }
      if (me != null && !_didInitialCenter) {
        _didInitialCenter = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _mapController.move(LatLng(me.latitude, me.longitude), 14);
        });
      }
      return ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [const Expanded(child: Header('CANLI KONVOY HARİTASI')), Text('${vehicles.length} araç', style: const TextStyle(color: yellow, fontWeight: FontWeight.bold))]),
        const SizedBox(height: 10),
        if (RoadProBus.room == null)
          const InfoTile(Icons.wifi_off, 'Gruba bağlı değilsin', 'Önce Telsiz sekmesinden iki telefonda aynı grup koduyla bağlan.', 'Bekliyor')
        else
          const InfoTile(Icons.wifi, 'Grup bağlantısı aktif', 'Aynı odadaki sürücüler canlı konumlarını paylaşabilir.', 'Bağlı'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            TextField(
              controller: _destinationController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchAndCreateRoute(),
              decoration: const InputDecoration(
                labelText: 'Gidilecek konum',
                hintText: 'Örn. Galata Kulesi, İstanbul',
                prefixIcon: Icon(Icons.location_on, color: yellow),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 9),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: _routeLoading ? null : _searchAndCreateRoute,
                icon: _routeLoading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.route),
                label: const Text('ROTA OLUŞTUR'),
                style: OutlinedButton.styleFrom(foregroundColor: yellow),
              )),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Rotayı temizle',
                onPressed: () {
                  RoadProBus.routeTarget.value = null;
                  _routePoints = [];
                  _instructions = [];
                  unawaited(_tts.stop());
                  setState(() => _routeStatus = 'Rota temizlendi.');
                },
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ]),
            Align(alignment: Alignment.centerLeft, child: Text(_routeStatus, style: const TextStyle(color: muted, fontSize: 11))),
            if (_instructions.isNotEmpty)
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                onPressed: _speakInstructions,
                icon: const Icon(Icons.volume_up, color: yellow),
                label: const Text('ROTA TALİMATLARINI SESLENDİR', style: TextStyle(color: yellow)),
              )),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(height: 350, child: ClipRRect(borderRadius: BorderRadius.circular(16), child: FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: points.length > 1 ? 12 : 6,
            onTap: (_, point) => _selectMapTarget(point),
          ),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.roadpro.app'),
            if (_routePoints.isNotEmpty)
              PolylineLayer(polylines: [Polyline(points: _routePoints, color: yellow, strokeWidth: 5)]),
            MarkerLayer(markers: markers),
          ],
        ))),
        const SizedBox(height: 12),
        const Header('ARAÇLAR ARASI MESAFE · GPS DOĞRUSAL'),
        if (vehicles.length < 2)
          const Padding(padding: EdgeInsets.all(12), child: Text('Mesafeleri görmek için konvoya en az iki sürücü bağlanmalı.', style: TextStyle(color: muted)))
        else
          ..._pairwiseDistances(vehicles),
        const SizedBox(height: 12),
        const Header('KONVOY SÜRÜCÜLERİ'),
        if (vehicles.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('Henüz araç konumu alınmadı. Telsize bağlanıp konum izni ver.', style: TextStyle(color: muted)))
        else
          ...vehicles.map((v) => _VehicleTile(name: v.name, lat: v.lat, lng: v.lng, isMe: v.name == '${RoadProBus.myName} (Ben)', myPosition: me)),
        const SizedBox(height: 8),
        const Text('Gizlilik: ROAD PRO rota ve konum geçmişini cihazda arşivlemez. Hedef arama için Nominatim, rota hesaplama için OSRM test servislerine konum/hedef isteği gönderilir; bu servislerin kendi kayıt politikaları ROAD PRO tarafından kontrol edilemez. Sesli talimatlar bu test sürümünde düğmeyle okutulur; otomatik dönüş anı yönlendirmesi sonraki aşamadır.', style: TextStyle(color: muted, fontSize: 11)),
      ]);
    },
  );

  List<Widget> _pairwiseDistances(List<_VehiclePosition> vehicles) {
    final rows = <Widget>[];
    for (var i = 0; i < vehicles.length; i++) {
      for (var j = i + 1; j < vehicles.length; j++) {
        final a = vehicles[i];
        final b = vehicles[j];
        final meters = Geolocator.distanceBetween(a.lat, a.lng, b.lat, b.lng);
        final label = meters < 1000 ? '${meters.round()} m' : '${(meters / 1000).toStringAsFixed(2)} km';
        rows.add(Container(
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(11)),
          child: Row(children: [
            const Icon(Icons.directions_car, color: yellow, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text('${a.name} ↔ ${b.name}', style: const TextStyle(fontSize: 12))),
            Text(label, style: const TextStyle(color: yellow, fontWeight: FontWeight.w900)),
          ]),
        ));
      }
    }
    return rows;
  }
}

class _VehiclePosition {
  final String name;
  final double lat;
  final double lng;
  const _VehiclePosition(this.name, this.lat, this.lng);
}

class _MapPin extends StatelessWidget {
  final String label; final Color color;
  const _MapPin({required this.label, required this.color});
  @override Widget build(BuildContext context) => Column(children: [
    Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(7), border: Border.all(color: color)), child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold))),
    Icon(Icons.location_on, color: color, size: 27),
  ]);
}

class _VehicleTile extends StatelessWidget {
  final String name; final double lat; final double lng; final bool isMe; final Position? myPosition;
  const _VehicleTile({required this.name, required this.lat, required this.lng, this.isMe = false, required this.myPosition});
  @override Widget build(BuildContext context) {
    final distance = myPosition == null ? null : Geolocator.distanceBetween(myPosition!.latitude, myPosition!.longitude, lat, lng);
    return Container(margin: const EdgeInsets.only(top: 7), padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12)), child: Row(children: [
      Icon(Icons.directions_car, color: isMe ? yellow : Colors.lightBlueAccent), const SizedBox(width: 9), Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold))),
      Text(distance == null ? 'Konum alındı' : (distance < 1000 ? '${distance.round()} m' : '${(distance / 1000).toStringAsFixed(1)} km'), style: const TextStyle(color: yellow, fontWeight: FontWeight.bold)),
    ]));
  }
}

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Header('KONVOY SÜRÜCÜLERİ'),
          const SizedBox(height: 12),
          const EmptyPanel(
            Icons.directions_car_filled,
            'Sürücü daveti',
            'Aynı konvoy grup kodunu paylaşarak sürücüyü telsiz ve canlı konum odasına davet edebilirsin.',
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('KONVOY GRUP KODU', style: TextStyle(color: yellow, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              const Text('Telsiz ekranında belirlediğin kodu diğer sürücülerle paylaş. Her sürücü kendi adını kullanarak bağlanmalı.', style: TextStyle(color: muted, height: 1.4)),
              const SizedBox(height: 10),
              const Text('Not: Yönetici onayı ve tek kullanımlık davet kodu için güvenli sunucu altyapısı henüz gereklidir.', style: TextStyle(color: Colors.orangeAccent, fontSize: 11)),
            ]),
          ),
        ],
      );
}

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Header('GRUPLARIM'),
          const SizedBox(height: 12),
          const EmptyPanel(
            Icons.groups_2_outlined,
            'Henüz grup oluşturulmadı',
            '10–30 kişilik özel telsiz grupları oluşturabileceksin.',
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: yellow,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.all(15),
              ),
              onPressed: () => info(
                context,
                'Grup oluştur',
                'Grup oluşturma, yönetici onayı ve ek güvenlik kodu backend ile birlikte eklenecek.',
              ),
              icon: const Icon(Icons.add),
              label: const Text(
                'YENİ GRUP OLUŞTUR',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const InfoTile(
            Icons.verified_user_outlined,
            'Yönetici onayı + güvenlik kodu',
            'İki katılım güvenliği yöntemi birlikte uygulanacak',
            'Planlandı',
          ),
        ],
      );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool location = false;
  bool notifications = true;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Header('GİZLİLİK VE GÜVENLİK'),
          const InfoTile(
            Icons.no_photography_outlined,
            'Ses ve rota kaydı',
            'ROAD PRO ses görüşmelerini veya yolculuk rotalarını arşivlemez. Harici servislerin istekleri kendi politikalarına tabidir.',
            'Kayıt yok',
          ),
          const SizedBox(height: 10),
          const InfoTile(
            Icons.lock,
            'Uçtan uca şifreleme',
            'Ses yalnızca yetkili grup cihazlarında çözülecek',
            'Hedef',
          ),
          const InfoTile(
            Icons.admin_panel_settings_outlined,
            'Grup yöneticisi onayı',
            'Yeni üyeler yönetici onayı olmadan katılamaz',
            'Dahil',
          ),
          const InfoTile(
            Icons.password,
            'Ek güvenlik kodu',
            'Gruba katılırken ikinci doğrulama',
            'Dahil',
          ),
          const SizedBox(height: 18),
          const Header('UYGULAMA AYARLARI'),
          SwitchListTile(
            value: location,
            activeThumbColor: yellow,
            onChanged: (v) => setState(() => location = v),
            title: const Text('Konum paylaşımını etkinleştir'),
            subtitle: const Text(
              'Şimdilik arayüz tercihi; canlı konum bağlı değil',
              style: TextStyle(color: muted, fontSize: 11),
            ),
          ),
          SwitchListTile(
            value: notifications,
            activeThumbColor: yellow,
            onChanged: (v) => setState(() => notifications = v),
            title: const Text('Bildirimler'),
          ),
          const Divider(color: Colors.white12, height: 30),
          const ListTile(
            leading: Icon(Icons.info_outline, color: yellow),
            title: Text('ROAD PRO'),
            subtitle: Text(
              'Sürüm 0.5.0 • Konvoy ve rota test paketi',
              style: TextStyle(color: muted),
            ),
          ),
        ],
      );
}

class Header extends StatelessWidget {
  final String text;
  const Header(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          color: yellow,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.1,
          fontSize: 12,
        ),
      );
}

class InfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String status;

  const InfoTile(this.icon, this.title, this.subtitle, this.status,
      {super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(children: [
          Icon(icon, color: yellow, size: 23),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            status,
            style: const TextStyle(color: yellow, fontSize: 10),
          ),
        ]),
      );
}

class EmptyPanel extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;

  const EmptyPanel(this.icon, this.title, this.detail, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(children: [
          Icon(icon, color: yellow, size: 48),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, height: 1.4),
          ),
        ]),
      );
}

void info(BuildContext context, String title, String message) =>
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: panel,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'TAMAM',
              style: TextStyle(color: yellow),
            ),
          ),
        ],
      ),
    );
