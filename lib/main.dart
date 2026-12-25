import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_tts/flutter_tts.dart';

const liveKitTokenServerId = 'roadpro-h8cs1q';
const defaultRoomName = 'road-pro-aile';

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
    'ARKADAŞLAR',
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
          actions: const [
            Padding(
              padding: EdgeInsets.all(16),
              child: Icon(Icons.wifi_off, color: muted),
            ),
          ],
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
              label: 'Arkadaşlar',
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
  String _participantName = 'road-pro-kullanici';
  final TextEditingController _nameController =
      TextEditingController(text: 'road-pro-kullanici');

  Future<void> _connect() async {
    if (_connecting || _connected) return;
    setState(() {
      _connecting = true;
      _status = 'Ses sunucusuna bağlanılıyor...';
    });

    try {
      final response = await http.post(
        Uri.parse('https://cloud-api.livekit.io/api/v2/sandbox/connection-details'),
        headers: {
          'X-Sandbox-ID': liveKitTokenServerId,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'room_name': defaultRoomName,
          'participant_identity': _nameController.text.trim().isEmpty
              ? 'road-pro-kullanici'
              : _nameController.text.trim(),
          'participant_name': _nameController.text.trim().isEmpty
              ? 'ROAD PRO Kullanıcısı'
              : _nameController.text.trim(),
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

      if (!mounted) {
        await room.disconnect();
        return;
      }
      setState(() {
        _room = room;
        _connected = true;
        _connecting = false;
        _participantName = _nameController.text.trim().isEmpty
            ? 'road-pro-kullanici'
            : _nameController.text.trim();
        _status = 'Bağlandı • Kanal: $defaultRoomName';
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

  Future<void> _disconnect() async {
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
    _nameController.dispose();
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
  final MapController _map = MapController();
  final TextEditingController _destination = TextEditingController();
  final FlutterTts _tts = FlutterTts();
  LatLng? _me;
  LatLng? _target;
  List<LatLng> _route = [];
  StreamSubscription<Position>? _positionSub;
  bool _locating = false;
  bool _routing = false;
  bool _voice = true;
  String _status = 'Konum bekleniyor';
  String _distanceText = '';

  @override
  void initState() {
    super.initState();
    _tts.setLanguage('tr-TR');
    _tts.setSpeechRate(0.48);
    _startLocation();
  }

  Future<void> _startLocation() async {
    if (_locating) return;
    setState(() { _locating = true; _status = 'GPS kontrol ediliyor...'; });
    try {
      final service = await Geolocator.isLocationServiceEnabled();
      if (!service) throw Exception('Cihazın konum/GPS hizmetini aç.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('ROAD PRO için konum izni gerekli. Uygulama ayarlarından izin ver.');
      }
      final first = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      final here = LatLng(first.latitude, first.longitude);
      setState(() { _me = here; _status = 'GPS aktif'; });
      _map.move(here, 15);
      await _positionSub?.cancel();
      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 8,
        ),
      ).listen((p) {
        if (!mounted) return;
        final next = LatLng(p.latitude, p.longitude);
        setState(() { _me = next; });
        if (_target != null) _updateDistance(next, _target!);
      });
    } catch (e) {
      if (mounted) setState(() => _status = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _updateDistance(LatLng a, LatLng b) {
    final meters = const Distance().as(LengthUnit.Meter, a, b);
    _distanceText = meters >= 1000
        ? '${(meters / 1000).toStringAsFixed(1)} km'
        : '${meters.round()} m';
  }

  Future<void> _buildRoute() async {
    final query = _destination.text.trim();
    if (query.isEmpty) {
      info(context, 'Hedef seç', 'Gidilecek yerin adını veya adresini yaz.');
      return;
    }
    if (_me == null) {
      await _startLocation();
      if (_me == null) return;
    }
    setState(() { _routing = true; _status = 'Hedef ve rota aranıyor...'; });
    try {
      final geoUri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': query, 'format': 'jsonv2', 'limit': '1',
      });
      final geo = await http.get(geoUri, headers: {
        'User-Agent': 'ROAD-PRO-navigation/0.3 (mobile app)',
      }).timeout(const Duration(seconds: 20));
      if (geo.statusCode != 200) throw Exception('Hedef araması başarısız.');
      final results = jsonDecode(geo.body) as List;
      if (results.isEmpty) throw Exception('Bu hedef bulunamadı. Daha açık adres yaz.');
      final lat = double.parse(results.first['lat'].toString());
      final lon = double.parse(results.first['lon'].toString());
      final target = LatLng(lat, lon);
      final origin = _me!;
      final routeUri = Uri.https('router.project-osrm.org',
          '/route/v1/driving/${origin.longitude},${origin.latitude};${lon},${lat}', {
        'overview': 'full', 'geometries': 'geojson', 'steps': 'true',
      });
      final routeResponse = await http.get(routeUri)
          .timeout(const Duration(seconds: 25));
      if (routeResponse.statusCode != 200) throw Exception('Rota servisine ulaşılamadı.');
      final body = jsonDecode(routeResponse.body) as Map<String, dynamic>;
      if (body['code'] != 'Ok' || (body['routes'] as List).isEmpty) {
        throw Exception('Bu hedef için araç rotası bulunamadı.');
      }
      final firstRoute = (body['routes'] as List).first as Map<String, dynamic>;
      final coordinates = (firstRoute['geometry']['coordinates'] as List)
          .map((p) => LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()))
          .toList();
      final meters = (firstRoute['distance'] as num).toDouble();
      final seconds = (firstRoute['duration'] as num).toDouble();
      if (!mounted) return;
      setState(() {
        _target = target;
        _route = coordinates;
        _distanceText = meters >= 1000
            ? '${(meters / 1000).toStringAsFixed(1)} km'
            : '${meters.round()} m';
        _status = 'Rota hazır • ${(seconds / 60).round()} dk';
      });
      _map.fitCamera(CameraFit.coordinates(
        coordinates: [origin, target],
        padding: const EdgeInsets.fromLTRB(45, 90, 45, 230),
      ));
      if (_voice) {
        await _tts.speak('Rota hazır. Mesafe ${_distanceText}. Tahmini süre ${(seconds / 60).round()} dakika.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _status = e.toString().replaceFirst('Exception: ', ''));
        info(context, 'Navigasyon', _status);
      }
    } finally {
      if (mounted) setState(() => _routing = false);
    }
  }

  Future<void> _speakRoute() async {
    if (_target == null) {
      info(context, 'Navigasyon', 'Önce bir hedef belirle ve rota oluştur.');
      return;
    }
    if (_voice) {
      await _tts.speak('Hedefe kalan kuş uçuşu mesafe $_distanceText. Rota haritada gösteriliyor. Yol koşullarına ve trafik işaretlerine dikkat et.');
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _destination.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Header('CANLI KONVOY HARİTASI')),
            IconButton(
              tooltip: 'Konumumu yenile',
              onPressed: _startLocation,
              icon: const Icon(Icons.my_location, color: yellow),
            ),
            IconButton(
              tooltip: 'Sesli bilgi',
              onPressed: () => setState(() => _voice = !_voice),
              icon: Icon(_voice ? Icons.volume_up : Icons.volume_off, color: yellow),
            ),
          ]),
          TextField(
            controller: _destination,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Hedef ara (ör. Sapanca, Sakarya)',
              prefixIcon: const Icon(Icons.search, color: yellow),
              suffixIcon: IconButton(
                onPressed: _routing ? null : _buildRoute,
                icon: _routing
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.alt_route, color: yellow),
              ),
              filled: true, fillColor: panel,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
            ),
            onSubmitted: (_) => _buildRoute(),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Icon(Icons.gps_fixed, size: 15, color: _me == null ? Colors.orange : Colors.green),
            const SizedBox(width: 6),
            Expanded(child: Text(_status, style: const TextStyle(color: muted, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (_target != null) Text(_distanceText, style: const TextStyle(color: yellow, fontWeight: FontWeight.bold)),
          ]),
        ]),
      ),
      Expanded(
        child: FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: const LatLng(41.0082, 28.9784),
            initialZoom: 10,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.roadpro.app',
            ),
            if (_route.isNotEmpty)
              PolylineLayer(polylines: [
                Polyline(points: _route, strokeWidth: 6, color: yellow),
              ]),
            MarkerLayer(markers: [
              if (_me != null)
                Marker(
                  point: _me!, width: 54, height: 54,
                  child: Container(
                    decoration: BoxDecoration(color: yellow, shape: BoxShape.circle,
                      border: Border.all(color: Colors.black, width: 3)),
                    child: const Icon(Icons.navigation, color: Colors.black, size: 29),
                  ),
                ),
              if (_target != null)
                Marker(
                  point: _target!, width: 48, height: 48,
                  child: const Icon(Icons.location_on, color: Colors.red, size: 44),
                ),
            ]),
            RichAttributionWidget(
              attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
            ),
          ],
        ),
      ),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: const BoxDecoration(color: panel, border: Border(top: BorderSide(color: Colors.white12))),
        child: Row(children: [
          const Icon(Icons.groups, color: yellow),
          const SizedBox(width: 8),
          const Expanded(child: Text('Konvoy üyeleri', style: TextStyle(fontWeight: FontWeight.bold))),
          Text(_me == null ? 'GPS bekleniyor' : '1 araç • sen', style: const TextStyle(color: muted, fontSize: 11)),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _speakRoute,
            style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black),
            child: const Text('YOL BİLGİSİ'),
          ),
        ]),
      ),
    ],
  );
}

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(children: [
          const Header('ARKADAŞLARIM'),
          const SizedBox(height: 12),
          const EmptyPanel(
            Icons.person_add_alt_1,
            'Henüz arkadaş eklenmedi',
            'Arkadaş daveti ve kişi listesi burada yer alacak.',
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
                'Arkadaş davet et',
                'Davet sistemi sunucu bağlantısı eklendiğinde etkinleşecek.',
              ),
              icon: const Icon(Icons.person_add),
              label: const Text(
                'ARKADAŞ DAVET ET',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ]),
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
            activeColor: yellow,
            onChanged: (v) => setState(() => location = v),
            title: const Text('Konum paylaşımını etkinleştir'),
            subtitle: const Text(
              'Şimdilik arayüz tercihi; canlı konum bağlı değil',
              style: TextStyle(color: muted, fontSize: 11),
            ),
          ),
          SwitchListTile(
            value: notifications,
            activeColor: yellow,
            onChanged: (v) => setState(() => notifications = v),
            title: const Text('Bildirimler'),
          ),
          const Divider(color: Colors.white12, height: 30),
          const ListTile(
            leading: Icon(Icons.info_outline, color: yellow),
            title: Text('ROAD PRO'),
            subtitle: Text(
              'Sürüm 0.3.0 • Harita ve GPS test paketi',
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
