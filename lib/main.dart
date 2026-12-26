// Flutter SDK uyumluluğu: material.dart bu projede doğru Flutter UI paketidir.
// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:webview_flutter/webview_flutter.dart';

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

class RoadProGroup {
  final String name;
  final String code;
  const RoadProGroup(this.name, this.code);
}

class RoadProBus {
  static Room? room;
  static String myName = '';
  static String myIdentity = '';
  static final ValueNotifier<String?> incomingCall = ValueNotifier(null);
  static Position? myPosition;
  static final ValueNotifier<Map<String, RoadProPeer>> peers = ValueNotifier({});
  static final ValueNotifier<RoadProRouteTarget?> routeTarget = ValueNotifier(null);
  static final ValueNotifier<int> resetSignal = ValueNotifier(0);
  static final ValueNotifier<String> selectedGroupCode = ValueNotifier('58321');
  static final ValueNotifier<int> connectGroupRequest = ValueNotifier(0);
  static final ValueNotifier<bool> locationSharing = ValueNotifier(true);
  static final ValueNotifier<List<RoadProGroup>> groups = ValueNotifier([]);
  static void clear() {
    room = null;
    myIdentity = '';
    incomingCall.value = null;
    _roomConnectionNotifier.value = null;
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
// Harita görünümü: koyu tema varsayılan; kullanıcı gündüz haritasına geçebilir.
final ValueNotifier<bool> roadProNightMap = ValueNotifier<bool>(true);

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
        home: const EntryGate(),
      );
}


class EntryGate extends StatefulWidget {
  const EntryGate({super.key});
  @override
  State<EntryGate> createState() => _EntryGateState();
}

class _EntryGateState extends State<EntryGate> {
  bool _entered = false;
  @override
  Widget build(BuildContext context) {
    if (_entered) return const MainShell();
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF181818), Color(0xFF050505), Color(0xFF000000)]),
        ),
        child: SafeArea(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Spacer(),
          Container(width: 116, height: 116, decoration: BoxDecoration(
            color: yellow, borderRadius: BorderRadius.circular(28),
            boxShadow: [BoxShadow(color: yellow.withValues(alpha: .22), blurRadius: 35, spreadRadius: 4)],
          ), alignment: Alignment.center,
            child: const Text('RP', style: TextStyle(color: Colors.black, fontSize: 48, fontWeight: FontWeight.w900, letterSpacing: -3))),
          const SizedBox(height: 24),
          const Text('ROAD PRO', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4)),
          const SizedBox(height: 8),
          const Text('KONVOY • NAVİGASYON • TELSİZ', style: TextStyle(color: yellow, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.7)),
          const Spacer(),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 34), child: SizedBox(width: double.infinity, height: 56,
            child: FilledButton.icon(
              onPressed: () => setState(() => _entered = true),
              style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              icon: const Icon(Icons.login), label: const Text('GİRİŞ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            ))),
          const SizedBox(height: 42),
        ])),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int tab = 0;
  final titles = const [
    'ROAD PRO',
    'CANLI TRAFİK',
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
        body: IndexedStack(index: tab, children: [
          const RadioScreen(),
          const TrafficEmergencyScreen(),
          const MapScreen(),
          const FriendsScreen(),
          GroupsScreen(onOpenRadio: () => setState(() => tab = 0)),
          const SettingsScreen(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          backgroundColor: const Color(0xFF111111),
          indicatorColor: yellow.withValues(alpha: .18),
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.radio_outlined),
              selectedIcon: Icon(Icons.radio, color: yellow),
              label: 'Telsiz',
            ),
            NavigationDestination(
              icon: Icon(Icons.traffic_outlined),
              selectedIcon: Icon(Icons.traffic, color: yellow),
              label: 'Trafik',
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


class TrafficEmergencyScreen extends StatefulWidget {
  const TrafficEmergencyScreen({super.key});

  @override
  State<TrafficEmergencyScreen> createState() => _TrafficEmergencyScreenState();
}

class _TrafficEmergencyScreenState extends State<TrafficEmergencyScreen> with TickerProviderStateMixin {
  late final WebViewController _trafficController;
  final AudioPlayer _publicStreamPlayer = AudioPlayer();
  final TextEditingController _streamUrlController = TextEditingController();
  late final AnimationController _waveController;
  bool _trafficLoading = true;
  bool _trafficFailed = false;
  bool _playing = false;
  String _streamStatus = 'Henüz yayın bağlanmadı';

  @override
  void initState() {
    super.initState();
    _trafficController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() { _trafficLoading = true; _trafficFailed = false; });
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _trafficLoading = false);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) {
            setState(() { _trafficLoading = false; _trafficFailed = true; });
          }
        },
        onNavigationRequest: (request) {
          final host = Uri.tryParse(request.url)?.host.toLowerCase() ?? '';
          // İBB sayfası uygulama içinde kalır; sayfadaki dış bağlantılar uygulamadan çıkarılmaz.
          if (host == 'uym.ibb.gov.tr' || host.endsWith('.ibb.gov.tr') || host.endsWith('.ibb.istanbul')) {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;
        },
      ))
      ..loadRequest(Uri.parse('https://uym.ibb.gov.tr/hizmetler/trafik-bilgilendirme'));
    _waveController = AnimationController(vsync: this, duration: const Duration(milliseconds: 850));
  }

  Future<void> _reloadTraffic() async {
    setState(() { _trafficLoading = true; _trafficFailed = false; });
    await _trafficController.reload();
  }

  Future<void> _togglePublicStream() async {
    if (_playing) {
      await _publicStreamPlayer.stop();
      _waveController.stop();
      if (mounted) setState(() { _playing = false; _streamStatus = 'Yayın durduruldu'; });
      return;
    }
    final raw = _streamUrlController.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      setState(() => _streamStatus = 'Geçerli bir HTTPS yayın adresi girin.');
      return;
    }
    try {
      setState(() => _streamStatus = 'Yayına bağlanılıyor...');
      await _publicStreamPlayer.play(UrlSource(raw));
      _waveController.repeat(reverse: true);
      if (mounted) setState(() { _playing = true; _streamStatus = 'Açık yayın çalıyor'; });
    } catch (_) {
      _waveController.stop();
      if (mounted) setState(() { _playing = false; _streamStatus = 'Yayın açılamadı. Adresi ve yayın iznini kontrol edin.'; });
    }
  }

  @override
  void dispose() {
    _publicStreamPlayer.dispose();
    _streamUrlController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  Widget _trafficPanel() => Container(
    height: 470,
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: yellow.withValues(alpha: .35))),
    clipBehavior: Clip.antiAlias,
    child: Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(children: [
          const Expanded(child: Text('İBB CANLI TRAFİK HARİTASI', style: TextStyle(color: yellow, fontWeight: FontWeight.w900))),
          IconButton(onPressed: _reloadTraffic, tooltip: 'Yenile', icon: const Icon(Icons.refresh, color: yellow)),
        ]),
      ),
      Expanded(child: Stack(children: [
        WebViewWidget(controller: _trafficController),
        if (_trafficLoading) const ColoredBox(color: Color(0xEE171717), child: Center(child: CircularProgressIndicator(color: yellow))),
        if (_trafficFailed) ColoredBox(color: panel, child: Center(child: Padding(padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, color: yellow, size: 38),
          const SizedBox(height: 10),
          const Text('İBB trafik bilgisi şu anda yüklenemedi.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: _reloadTraffic, icon: const Icon(Icons.refresh), label: const Text('TEKRAR DENE'), style: OutlinedButton.styleFrom(foregroundColor: yellow)),
        ])))),
      ])),
    ]),
  );

  Widget _radioIllustration() => AnimatedBuilder(
    animation: _waveController,
    builder: (context, _) {
      final pulse = _playing ? _waveController.value : 0.0;
      return SizedBox(
        height: 310,
        child: Stack(alignment: Alignment.center, children: [
          Image.asset('assets/images/roadpro_radio.png', height: 305, fit: BoxFit.contain),
          if (_playing)
            Positioned(
              bottom: 28,
              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: List.generate( nineBars, (i) {
                final h = 7 + (sin((pulse * pi * 2) + i * .72).abs() * 23);
                return Container(width: 5, height: h, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(5), boxShadow: [BoxShadow(color: yellow.withValues(alpha: .35), blurRadius: 7)]));
              })),
            ),
        ]),
      );
    },
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF24200B), borderRadius: BorderRadius.circular(14), border: Border.all(color: yellow.withValues(alpha: .5))),
        child: const Row(children: [
          Icon(Icons.traffic, color: yellow, size: 28),
          SizedBox(width: 10),
          Expanded(child: Text('İBB trafik yoğunluğu, kaza duyuruları, kapalı yollar ve yol çalışmalarını ROAD PRO içinden takip edin.', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
        ]),
      ),
      const SizedBox(height: 12),
      _trafficPanel(),
      const SizedBox(height: 18),
      const Text('AÇIK YAYIN DİNLE', style: TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: 1)),
      const SizedBox(height: 8),
      Card(color: panel, child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
        _radioIllustration(),
        Text(_playing ? 'YAYIN DİNLENİYOR' : 'TELSİZ YAYINI', style: const TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 5),
        Text(_streamStatus, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 12),
        TextField(controller: _streamUrlController, keyboardType: TextInputType.url, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'İzinli açık yayın HTTPS adresi', hintText: 'https://...', border: OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _togglePublicStream, style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 13)), icon: Icon(_playing ? Icons.stop_rounded : Icons.graphic_eq_rounded), label: Text(_playing ? 'DİNLEMEYİ DURDUR' : 'AÇIK YAYINI DİNLE', style: const TextStyle(fontWeight: FontWeight.w900)))),
        const SizedBox(height: 8),
        const Text('Yalnızca yayıncısı tarafından herkese açık ve dinlenmesine izin verilmiş internet yayınları desteklenir. Özel kurum telsizleri dinlenmez.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
      ]))),
      const SizedBox(height: 8),
      const Text('Not: İBB haritası ve duyuruları uygulama içindeki görüntüleyicide açılır; dış tarayıcıya yönlendirme yapılmaz. Canlı verinin güncelliği İBB servislerinin erişilebilirliğine bağlıdır.', style: TextStyle(color: muted, fontSize: 11)),
    ],
  );
}

const int nineBars = 9;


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
  final AudioPlayer _ringPlayer = AudioPlayer();
  bool _incomingDialogOpen = false;
  final TextEditingController _nameController =
      TextEditingController(text: 'Surucu-1');
  final TextEditingController _groupController =
      TextEditingController(text: RoadProBus.selectedGroupCode.value);
  dynamic _roomListener;
  StreamSubscription<Position>? _positionSubscription;
  Timer? _locationHeartbeatTimer;
  String get _roomName => 'roadpro-${_groupController.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '')}';

  @override
  void initState() {
    super.initState();
    RoadProBus.resetSignal.addListener(_handleResetSignal);
    RoadProBus.connectGroupRequest.addListener(_handleConnectGroupRequest);
    RoadProBus.selectedGroupCode.addListener(_syncSelectedGroupCode);
    RoadProBus.locationSharing.addListener(_onLocationSharingChanged);
    RoadProBus.incomingCall.addListener(_handleIncomingCall);
    unawaited(_ringPlayer.setReleaseMode(ReleaseMode.loop));
  }

  Future<void> _handleConnectGroupRequest() async {
    final requestedCode = RoadProBus.selectedGroupCode.value.trim();
    if (requestedCode.isEmpty || _connecting) return;
    if (_connected) {
      if (_groupController.text.trim() == requestedCode) return;
      await _disconnect();
    }
    if (!mounted) return;
    _groupController.text = requestedCode;
    setState(() {});
    await _connect();
  }

  void _syncSelectedGroupCode() {
    if (!_connected && !_connecting && mounted) {
      _groupController.text = RoadProBus.selectedGroupCode.value;
      setState(() {});
    }
  }

  Future<void> _connectToGroup(RoadProGroup group) async {
    final code = group.code.trim();
    if (code.isEmpty || _connecting) return;
    if (_connected) {
      if (_groupController.text.trim() == code) return;
      await _disconnect();
    }
    if (!mounted) return;
    RoadProBus.selectedGroupCode.value = code;
    _groupController.text = code;
    setState(() {});
    await _connect();
  }

  void _onLocationSharingChanged() {
    if (!RoadProBus.locationSharing.value) {
      _positionSubscription?.cancel();
      _positionSubscription = null;
      _locationHeartbeatTimer?.cancel();
      _locationHeartbeatTimer = null;
      RoadProBus.myPosition = null;
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
    } else if (_connected && _room != null) {
      unawaited(_startLocationSharing());
    }
  }

  void _handleResetSignal() {
    if (_connected || _room != null) {
      _disconnect();
    }
  }

  Future<void> _connect() async {
    if (_connecting || _connected) return;
    RoadProBus.selectedGroupCode.value = _groupController.text.trim();
    setState(() {
      _connecting = true;
    });

    try {
      final enteredName = _nameController.text.trim();
      final participantName = enteredName.isEmpty
          ? 'ROAD PRO ${DateTime.now().millisecondsSinceEpoch % 10000}'
          : enteredName;
      final identityBase = enteredName.isEmpty
          ? 'roadpro'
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
      _roomConnectionNotifier.value = room;
      RoadProBus.myName = participantName;
      RoadProBus.myIdentity = participantIdentity;
      // Sesli telsiz bağlantısı konum iznine bağlı değildir.
      // Konum paylaşımı kullanıcı izin verdiğinde ayrıca başlatılır.
      if (RoadProBus.locationSharing.value) {
        // GPS izni telsiz bağlantısını engellemez; izin ayrı olarak istenir.
        unawaited(_startLocationSharing());
      }

      if (!mounted) {
        await room.disconnect();
        return;
      }
      setState(() {
        _room = room;
        _connected = true;
        _connecting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _connected = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bağlantı kurulamadı: $e')),
      );
    }
  }

  void _onDataReceived(DataReceivedEvent event) {
    try {
      final data = jsonDecode(utf8.decode(event.data)) as Map<String, dynamic>;
      if (event.topic == 'roadpro-call') {
        final target = data['target']?.toString();
        if (target == RoadProBus.myIdentity) {
          RoadProBus.incomingCall.value = data['caller']?.toString() ?? 'Bir konvoy sürücüsü';
        }
        return;
      }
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

  void _handleIncomingCall() {
    final caller = RoadProBus.incomingCall.value;
    if (caller == null || !mounted || _incomingDialogOpen) return;
    _incomingDialogOpen = true;
    unawaited(_ringPlayer.play(AssetSource('sounds/roadpro_ring.wav')));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Row(children: [Icon(Icons.phone_in_talk, color: yellow), SizedBox(width: 10), Text('SÜRÜCÜ ÇAĞRISI')]),
          content: Text('$caller seni çağırıyor.', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          actions: [FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            icon: const Icon(Icons.call_end), label: const Text('ZİLİ DURDUR'),
          )],
        ),
      );
      await _ringPlayer.stop();
      RoadProBus.incomingCall.value = null;
      _incomingDialogOpen = false;
    });
  }

  Future<void> _callDriver(String identity, String name) async {
    if (!_connected || _room?.localParticipant == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Önce konvoy grubuna bağlan.')));
      return;
    }
    try {
      await _room!.localParticipant!.publishData(
        utf8.encode(jsonEncode({'target': identity, 'caller': RoadProBus.myName, 'sentAt': DateTime.now().toIso8601String()})),
        reliable: true,
        topic: 'roadpro-call',
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name çağrılıyor.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Çağrı gönderilemedi: $e')));
    }
  }

  Future<void> _startLocationSharing({bool requestPermission = true}) async {
    if (!RoadProBus.locationSharing.value) return;

    var permission = await Geolocator.checkPermission();
    if (requestPermission && permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    Future<void> publishPosition(Position position) async {
      if (!RoadProBus.locationSharing.value || _room?.localParticipant == null) return;
      try {
        await _room!.localParticipant!.publishData(
          utf8.encode(jsonEncode({
            'name': RoadProBus.myName,
            'lat': position.latitude,
            'lng': position.longitude,
            'time': DateTime.now().toIso8601String(),
          })),
          reliable: false,
          topic: 'roadpro-location',
        );
      } catch (_) {}
    }

    await _positionSubscription?.cancel();
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((position) {
      if (!RoadProBus.locationSharing.value) return;
      RoadProBus.myPosition = position;
      // Harita ve mesafe listesi kendi GPS konumumuz değişince de yenilenir.
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
      unawaited(publishPosition(position));
    });

    try {
      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      RoadProBus.myPosition = current;
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
      await publishPosition(current);

      // Araç sabit dursa bile diğer sürücüler konumunun güncel olduğunu görür.
      _locationHeartbeatTimer?.cancel();
      _locationHeartbeatTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        final latest = RoadProBus.myPosition;
        if (latest != null && RoadProBus.locationSharing.value) {
          unawaited(publishPosition(latest));
        }
      });
    } catch (_) {}
  }

  Future<void> _disconnect() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _locationHeartbeatTimer?.cancel();
    _locationHeartbeatTimer = null;
    _roomListener?.dispose();
    _roomListener = null;
    RoadProBus.clear();
    _roomConnectionNotifier.value = null;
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
    });
  }

  Future<void> _setTalking(bool value) async {
    if (!_connected || _room == null || _talking == value) return;
    try {
      await _room!.localParticipant?.setMicrophoneEnabled(value);
      if (!mounted) return;
      setState(() {
        _talking = value;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Mikrofon açılamadı: $e')));
    }
  }

  @override
  void dispose() {
    RoadProBus.resetSignal.removeListener(_handleResetSignal);
    RoadProBus.connectGroupRequest.removeListener(_handleConnectGroupRequest);
    RoadProBus.selectedGroupCode.removeListener(_syncSelectedGroupCode);
    RoadProBus.locationSharing.removeListener(_onLocationSharingChanged);
    RoadProBus.incomingCall.removeListener(_handleIncomingCall);
    unawaited(_ringPlayer.stop());
    unawaited(_ringPlayer.dispose());
    _nameController.dispose();
    _groupController.dispose();
    _positionSubscription?.cancel();
    _locationHeartbeatTimer?.cancel();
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
          ValueListenableBuilder<List<RoadProGroup>>(
            valueListenable: RoadProBus.groups,
            builder: (context, groups, _) {
              final visibleGroups = groups.isEmpty
                  ? <RoadProGroup>[RoadProGroup('Aile Grubu', RoadProBus.selectedGroupCode.value)]
                  : groups;
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: yellow.withValues(alpha: .4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.groups, color: yellow, size: 27),
                      SizedBox(width: 10),
                      Expanded(child: Text('GRUPLARIM', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                      Icon(Icons.wifi_tethering, color: yellow),
                    ]),
                    const SizedBox(height: 10),
                    ...visibleGroups.map((group) {
                      final selected = RoadProBus.selectedGroupCode.value == group.code;
                      return Container(
                        margin: const EdgeInsets.only(top: 7),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: selected ? yellow.withValues(alpha: .08) : Colors.white.withValues(alpha: .035),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: selected ? yellow.withValues(alpha: .55) : Colors.white12),
                        ),
                        child: Row(children: [
                          Expanded(child: InkWell(
                            onTap: () => _connectToGroup(group),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(group.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                              if (selected) const Text('SEÇİLİ GRUP', style: TextStyle(color: yellow, fontSize: 9, fontWeight: FontWeight.w800)),
                            ]),
                          )),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              if (!_connected && !_connecting) RoadProBus.selectedGroupCode.value = group.code;
                              await Clipboard.setData(ClipboardData(text: group.code));
                              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Konvoy grup kodu kopyalandı.')));
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: yellow,
                              side: const BorderSide(color: yellow),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.copy, size: 15),
                            label: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('KONVOY GRUP KODU', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700)),
                              Text(group.code, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                            ]),
                          ),
                        ]),
                      );
                    }),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _groupController,
            enabled: !_connected && !_connecting,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, letterSpacing: 2),
            decoration: const InputDecoration(
              labelText: 'Telsiz frekansı / kanal kodu',
              hintText: 'Örn. 58321 (diğer cihazlarda aynı olmalı)',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.groups_outlined),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Aynı kanal kodunu giren cihazlar internet üzerinden aynı dijital telsiz odasına bağlanır. Konum/adres girmen gerekmez.', style: TextStyle(color: muted, fontSize: 11)),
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
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _CompactStatusCard(
              icon: _connected ? Icons.wifi : Icons.wifi_off,
              title: 'BAĞLANTI',
              value: _connected ? 'Bağlı' : (_connecting ? 'Bağlanıyor' : 'Kapalı'),
              color: _connected ? Colors.greenAccent : muted,
            )),
            const SizedBox(width: 6),
            Expanded(child: _CompactStatusCard(
              icon: Icons.graphic_eq,
              title: 'LIVEKIT SES',
              value: _connected ? 'Aktif' : 'Bekliyor',
              color: _connected ? Colors.greenAccent : muted,
            )),
            const SizedBox(width: 6),
            const Expanded(child: _CompactStatusCard(
              icon: Icons.lock_outline,
              title: 'SES GÜVENLİĞİ',
              value: 'Aktarım şifreli',
              color: yellow,
            )),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Ses aktarımı LiveKit tarafından şifrelenir. Grup anahtarlı uçtan uca şifreleme henüz etkin değildir.', style: TextStyle(color: muted, fontSize: 10)),
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 16),
          const Header('KONVOY SÜRÜCÜLERİ · ÇAĞIR'),
          const SizedBox(height: 7),
          ValueListenableBuilder<Map<String, RoadProPeer>>(
            valueListenable: RoadProBus.peers,
            builder: (context, peers, _) {
              if (peers.isEmpty) return const Text('Çağırabileceğin başka sürücü henüz bağlı değil.', style: TextStyle(color: muted, fontSize: 12));
              return Column(children: peers.entries.map((entry) => Container(
                margin: const EdgeInsets.only(bottom: 7), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Icon(Icons.directions_car_filled, color: yellow), const SizedBox(width: 10),
                  Expanded(child: Text(entry.value.name, style: const TextStyle(fontWeight: FontWeight.w800))),
                  FilledButton.icon(
                    onPressed: _connected ? () => _callDriver(entry.key, entry.value.name) : null,
                    style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, visualDensity: VisualDensity.compact),
                    icon: const Icon(Icons.phone, size: 16), label: const Text('ÇAĞIR'),
                  ),
                ]),
              )).toList());
            },
          ),
          const SizedBox(height: 12),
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
  String _lastDriverFitSignature = '';
  Timer? _peerExpiryTimer;
  int _tileRefreshKey = 0;
  List<LatLng> _routePoints = [];
  List<String> _instructions = [];
  bool _routeLoading = false;
  bool _selectingMapTarget = false;
  bool _voiceInstructionsEnabled = true;
  String _routeStatus = 'Gideceğin yeri yazarak rota oluştur.';
  RoadProRouteTarget? _activeTarget;

  @override
  void initState() {
    super.initState();
    RoadProBus.routeTarget.addListener(_onTargetChanged);
    roadProNightMap.addListener(_onMapThemeChanged);
    _peerExpiryTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_tts.setLanguage('tr-TR'));
    unawaited(_tts.setSpeechRate(0.48));
  }

  void _onMapThemeChanged() {
    if (mounted) setState(() {});
  }

  // API anahtarı isteyen Carto katmanı yerine anahtarsız OSM kullanılır.
  // Gece görünümü yalnızca harita döşemelerine renk filtresi uygular;
  // rota çizgisi ve araç işaretçileri normal renklerinde kalır.
  String get _tileUrl => 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  Widget _buildMapTiles({required bool night, required Key key}) {
    final tiles = TileLayer(
      key: key,
      urlTemplate: _tileUrl,
      userAgentPackageName: 'com.roadpro.app',
    );
    if (!night) return tiles;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        0.42, 0, 0, 0, 0,
        0, 0.45, 0, 0, 0,
        0, 0, 0.58, 0, 0,
        0, 0, 0, 1, 0,
      ]),
      child: tiles,
    );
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
      // routeTarget dinleyicisi rotayı tek noktadan hesaplar. Önceki sürümde
      // burada ayrıca _buildRoute çağrıldığı için aynı rota iki kez isteniyordu.
      _activeTarget = null;
      RoadProBus.routeTarget.value = target;
      try {
        await RoadProBus.room?.localParticipant?.publishData(
          utf8.encode(jsonEncode({'name': target.name, 'lat': target.latitude, 'lng': target.longitude})),
          reliable: true,
          topic: 'roadpro-route',
        );
      } catch (_) {
        // Yerel cihaz rotayı hesaplamaya devam eder; grup senkronu başarısızsa
        // tek başına rota oluşturmayı engelleme.
      }
    } catch (e) {
      if (mounted) setState(() { _routeLoading = false; _routeStatus = 'Rota oluşturulamadı: $e'; });
    }
  }

  Future<void> _buildRoute(RoadProRouteTarget target, {required bool announce}) async {
    if (mounted) setState(() { _routeLoading = true; _routeStatus = 'Konum alınıyor ve sürüş rotası hesaplanıyor...'; });
    try {
      Position? position = RoadProBus.myPosition;
      if (position == null) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          throw Exception('Rota için cihaz konum izni gerekli. Telsiz kullanımı için bu izin gerekmez.');
        }
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) throw Exception('Telefonun konum/GPS hizmetini aç.');
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
        );
        RoadProBus.myPosition = position;
      }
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
      if (announce && _voiceInstructionsEnabled) {
        await _tts.speak('Rota oluşturuldu. Mesafe $km kilometre. Tahmini süre $minutes dakika. ${steps.isNotEmpty ? steps.first : 'Hedefe doğru ilerleyin.'}');
      }
    } catch (e) {
      if (mounted) setState(() => _routeStatus = 'Rota hesaplanamadı: $e');
    } finally {
      if (mounted) setState(() => _routeLoading = false);
    }
  }

  Future<void> _speakInstructions() async {
    if (!_voiceInstructionsEnabled || _instructions.isEmpty) return;
    await _tts.speak(_instructions.take(8).join('. '));
  }

  void _selectMapTarget(LatLng point) {
    final target = RoadProRouteTarget('Haritadan seçilen hedef', point.latitude, point.longitude);
    _destinationController.text = target.name;
    _activeTarget = null;
    if (mounted) setState(() => _selectingMapTarget = false);
    RoadProBus.routeTarget.value = target;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Hedef seçildi. Sürüş rotası hesaplanıyor.')),
    );
    final participant = RoadProBus.room?.localParticipant;
    if (participant != null) {
      unawaited(participant.publishData(
        utf8.encode(jsonEncode({'name': target.name, 'lat': target.latitude, 'lng': target.longitude})),
        reliable: true,
        topic: 'roadpro-route',
      ).catchError((_) {}));
    }
  }

  @override
  void dispose() {
    RoadProBus.routeTarget.removeListener(_onTargetChanged);
    roadProNightMap.removeListener(_onMapThemeChanged);
    _peerExpiryTimer?.cancel();
    _destinationController.dispose();
    unawaited(_tts.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, RoadProPeer>>(
    valueListenable: RoadProBus.peers,
    builder: (context, peers, _) {
      // Son 35 saniyede konum göndermeyen cihazlar canlı listeden çıkarılır.
      // Böylece gruptan ayrılan veya konum paylaşımını kapatan araçlar takılı kalmaz.
      final now = DateTime.now();
      final activePeerEntries = peers.entries.where((entry) =>
        now.difference(entry.value.updatedAt) <= const Duration(seconds: 35)).toList();
      final activePeers = activePeerEntries.map((entry) => entry.value).toList();
      final me = RoadProBus.myPosition;
      final points = <LatLng>[];
      if (me != null) points.add(LatLng(me.latitude, me.longitude));
      for (final p in activePeers) { points.add(LatLng(p.latitude, p.longitude)); }
      final center = points.isNotEmpty ? points.first : const LatLng(39.0, 35.0);
      final markers = <Marker>[];
      var vehicleNumber = 1;
      const driverColors = [Color(0xFF37B7FF), Color(0xFFFF9F43), Color(0xFFB388FF), Color(0xFFFF6B9A), Color(0xFF42D6C5), Color(0xFFFFD400)];
      if (me != null) {
        markers.add(Marker(point: LatLng(me.latitude, me.longitude), width: 124, height: 76,
          child: _DriverMapMarker(number: vehicleNumber++, name: RoadProBus.myName.isEmpty ? 'BEN' : RoadProBus.myName, color: const Color(0xFF42D66B))));
      }
      for (final p in activePeers) {
        final color = driverColors[(vehicleNumber - 1) % driverColors.length];
        markers.add(Marker(point: LatLng(p.latitude, p.longitude), width: 124, height: 76,
          child: _DriverMapMarker(number: vehicleNumber++, name: p.name, color: color)));
      }
      final target = RoadProBus.routeTarget.value;
      if (target != null) {
        markers.add(Marker(point: LatLng(target.latitude, target.longitude), width: 110, height: 60, child: const _MapPin(label: 'HEDEF', color: Colors.redAccent)));
      }
      final vehicles = <_VehiclePosition>[];
      if (me != null) vehicles.add(_VehiclePosition('${RoadProBus.myName} (Ben)', me.latitude, me.longitude));
      for (final p in activePeers) { vehicles.add(_VehiclePosition(p.name, p.latitude, p.longitude)); }
      if (me != null && !_didInitialCenter) {
        _didInitialCenter = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _mapController.move(LatLng(me.latitude, me.longitude), 14);
        });
      }
      // Konvoya yeni araç katıldığında harita tüm araçları kapsayacak şekilde
      // bir kez uzaklaştırılır. Her GPS güncellemesinde kamerayı oynatmayız.
      final driverFitSignature = activePeerEntries.map((entry) => entry.key).toList()..sort();
      final fitSignature = driverFitSignature.join('|');
      if (points.length > 1 && fitSignature != _lastDriverFitSignature && _routePoints.length < 2) {
        _lastDriverFitSignature = fitSignature;
        final fitPoints = List<LatLng>.unmodifiable(points);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || fitPoints.length < 2 || _routePoints.length > 1) return;
          try {
            _mapController.fitCamera(CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(fitPoints),
              padding: const EdgeInsets.fromLTRB(48, 74, 48, 48),
            ));
          } catch (_) {
            // Tekrarlanan/çok yakın koordinatlarda mevcut kamera korunur.
          }
        });
      }
      return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
        Row(children: [
          const Expanded(child: Text('ROAD PRO · KONVOY', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: .8, fontSize: 15))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: (RoadProBus.room != null ? Colors.greenAccent : muted).withValues(alpha: .13), borderRadius: BorderRadius.circular(20)), child: Text(RoadProBus.room != null ? 'Konvoy bağlı' : 'Bağlı değil', style: TextStyle(color: RoadProBus.room != null ? Colors.greenAccent : muted, fontSize: 10, fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 14),
        const Text('Konvoy Navigasyonu', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withValues(alpha: .07))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Icon(Icons.location_on_outlined, color: yellow, size: 19), const SizedBox(width: 7), const Text('Gidilecek konum', style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700))]),
            TextField(
              controller: _destinationController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchAndCreateRoute(),
              decoration: const InputDecoration(hintText: 'Hedef adresi veya yer adı yazın', border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.only(left: 26, top: 8, bottom: 10)),
            ),
            const Divider(height: 1, color: Colors.white24),
            InkWell(
              onTap: () => setState(() => _selectingMapTarget = !_selectingMapTarget),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 3),
                child: Row(children: [
                  Icon(_selectingMapTarget ? Icons.check_circle : Icons.my_location, color: yellow, size: 17),
                  const SizedBox(width: 8),
                  Text(_selectingMapTarget ? 'Haritada bir noktaya dokun' : 'Haritadan hedef seç', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  if (_selectingMapTarget) const Text('SEÇİM AÇIK', style: TextStyle(color: yellow, fontSize: 9, fontWeight: FontWeight.w900)),
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _routeLoading ? null : _searchAndCreateRoute,
          icon: _routeLoading ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : const Icon(Icons.alt_route, size: 19),
          label: Text(_routeLoading ? 'ROTA HAZIRLANIYOR' : 'ROTA OLUŞTUR', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5)),
          style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        )),
        const SizedBox(height: 14),
        Row(children: [
          const Expanded(child: Text('KONVOY TAKİBİ', style: TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 12))),
          Text('${vehicles.length} sürücü', style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: .10)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 18, offset: const Offset(0, 7))]),
          child: SizedBox(height: 330, child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(initialCenter: center, initialZoom: points.length > 1 ? 12 : 6, onTap: (_, point) { if (_selectingMapTarget) _selectMapTarget(point); }),
                children: [
                  _buildMapTiles(night: roadProNightMap.value, key: ValueKey('map-tiles-$_tileRefreshKey-${roadProNightMap.value}')),
                  if (_routePoints.length > 1) PolylineLayer(polylines: [
                    Polyline(points: _routePoints, color: const Color(0xFF9B4DFF).withValues(alpha: .35), strokeWidth: 13),
                    Polyline(points: _routePoints, color: roadProNightMap.value ? const Color(0xFFB66BFF) : const Color(0xFF1677FF), strokeWidth: 5),
                  ]),
                  MarkerLayer(markers: markers),
                ],
              ),
              Positioned(left: 10, top: 10, child: Row(mainAxisSize: MainAxisSize.min, children: [
                _mapThemeButton(context, night: true),
                const SizedBox(width: 5),
                _mapThemeButton(context, night: false),
              ])),
              if (_selectingMapTarget)
                Positioned(left: 12, right: 12, bottom: 12, child: IgnorePointer(child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xEE171717), borderRadius: BorderRadius.circular(12), border: Border.all(color: yellow.withValues(alpha: .7))),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.touch_app, color: yellow, size: 17), SizedBox(width: 8), Text('Hedef olarak belirlemek için haritaya dokun', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))]),
                ))),
              Positioned(right: 10, top: 10, child: Row(children: [
                Material(color: const Color(0xDD171717), borderRadius: BorderRadius.circular(12), child: IconButton(tooltip: 'Haritayı yenile', onPressed: () => setState(() => _tileRefreshKey++), icon: const Icon(Icons.refresh, color: yellow))),
                const SizedBox(width: 6),
                Material(color: const Color(0xDD171717), borderRadius: BorderRadius.circular(12), child: IconButton(tooltip: 'Tam ekran', onPressed: () => _openFullScreenMap(markers, center), icon: const Icon(Icons.fullscreen, color: yellow))),
              ])),
              if (_routePoints.length < 2 && vehicles.isEmpty)
                Positioned(left: 12, right: 12, bottom: 12, child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xDD101010), borderRadius: BorderRadius.circular(12)), child: const Text('Konvoy konumları ve oluşturduğun rota burada canlı görünecek.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11)))),
            ]),
          )),
        ),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(child: Row(children: [const Icon(Icons.directions_car, color: yellow, size: 15), const SizedBox(width: 5), Expanded(child: Text(RoadProBus.myName.isEmpty ? 'Sürücü 1 · Sen' : 'Sürücü 1 · ${RoadProBus.myName}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis))])),
          const Row(children: [Icon(Icons.groups_2_outlined, color: yellow, size: 15), SizedBox(width: 5), Text('Konvoy', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700))]),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: .07))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Expanded(child: Text('Rota bilgileri', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14))), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.greenAccent.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)), child: Text(_routePoints.length > 1 ? 'Hazır' : 'Bekliyor', style: const TextStyle(color: Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.bold)))]),
            const SizedBox(height: 12),
            _routeInfoRow('Mesafe', _routePoints.length > 1 ? _routeStatus.split(' • ').first : 'Hesaplanacak'),
            const SizedBox(height: 8),
            _routeInfoRow('Tahmini süre', _routePoints.length > 1 && _routeStatus.split(' • ').length > 1 ? _routeStatus.split(' • ')[1] : 'Hesaplanacak'),
            if (_routeStatus.startsWith('Rota')) ...[const SizedBox(height: 8), Text(_routeStatus, style: const TextStyle(color: muted, fontSize: 10))],
          ]),
        ),
        const SizedBox(height: 9),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _routePoints.length > 1 ? _speakInstructions : null,
          icon: const Icon(Icons.navigation, size: 17),
          label: const Text('NAVİGASYONU BAŞLAT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .4)),
          style: FilledButton.styleFrom(backgroundColor: _routePoints.length > 1 ? const Color(0xFF292929) : panel, foregroundColor: _routePoints.length > 1 ? yellow : muted, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
        )),
        if (_instructions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('${_instructions.length} adım • ${_voiceInstructionsEnabled ? 'Sesli yönlendirme açık' : 'Sesli yönlendirme kapalı'}', style: const TextStyle(color: muted, fontSize: 10))),
            IconButton(tooltip: 'Sesli talimatları aç', onPressed: () { setState(() => _voiceInstructionsEnabled = true); _speakInstructions(); }, icon: const Icon(Icons.volume_up, color: yellow)),
            IconButton(tooltip: 'Sesi kapat', onPressed: () { setState(() => _voiceInstructionsEnabled = false); unawaited(_tts.stop()); }, icon: const Icon(Icons.volume_off, color: muted)),
          ]),
        ],
        const SizedBox(height: 14),
        const Header('CANLI ARAÇLAR ARASI GPS MESAFESİ'),
        if (vehicles.length < 2)
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Canlı mesafeleri görmek için en az iki sürücünün konum paylaşımı açık olmalı.', style: TextStyle(color: muted, fontSize: 12)))
        else ..._pairwiseDistances(vehicles),
        const SizedBox(height: 12),
        const Header('KONVOY SÜRÜCÜLERİ'),
        if (vehicles.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Text('Henüz araç konumu alınmadı. Telsize bağlanıp konum izni ver.', style: TextStyle(color: muted, fontSize: 12)))
        else ...vehicles.map((v) => _VehicleTile(name: v.name, lat: v.lat, lng: v.lng, isMe: v.name == '${RoadProBus.myName} (Ben)', myPosition: me)),
        const SizedBox(height: 10),
        const Text('Harita © OpenStreetMap. Hedef arama Nominatim, rota hesaplama OSRM test servisleriyle yapılır.', style: TextStyle(color: muted, fontSize: 10, height: 1.4)),
      ]);
    },
  );

  Widget _routeInfoRow(String label, String value) => Row(children: [
    Expanded(child: Text(label, style: const TextStyle(color: muted, fontSize: 12))),
    Text(value, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
  ]);

  Widget _mapThemeButton(BuildContext context, {required bool night}) {
    final selected = roadProNightMap.value == night;
    return OutlinedButton.icon(
      onPressed: () => roadProNightMap.value = night,
      icon: Icon(night ? Icons.dark_mode : Icons.light_mode, size: 18),
      label: Text(night ? 'GECE' : 'GÜNDÜZ'),
      style: OutlinedButton.styleFrom(
        foregroundColor: selected ? Colors.black : yellow,
        backgroundColor: selected ? yellow : panel,
        side: BorderSide(color: selected ? yellow : Colors.white24),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      ),
    );
  }

  void _openFullScreenMap(List<Marker> markers, LatLng center) {
    if (_routePoints.length < 2) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _FullScreenRouteMap(
        routePoints: List<LatLng>.unmodifiable(_routePoints),
        markers: List<Marker>.unmodifiable(markers),
        center: center,
        status: _routeStatus,
        nightMap: roadProNightMap.value,
      ),
    ));
  }

  List<Widget> _pairwiseDistances(List<_VehiclePosition> vehicles) {
    final rows = <Widget>[];
    for (var i = 0; i < vehicles.length; i++) {
      for (var j = i + 1; j < vehicles.length; j++) {
        final a = vehicles[i];
        final b = vehicles[j];
        final meters = Geolocator.distanceBetween(a.lat, a.lng, b.lat, b.lng);
        final label = meters < 1000
            ? '${meters.round()} m'
            : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
        rows.add(Container(
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(11)),
          child: Row(children: [
            const Icon(Icons.directions_car, color: yellow, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text('${i + 1}. Sürücü (${a.name}) ↔ ${j + 1}. Sürücü (${b.name})', style: const TextStyle(fontSize: 12))),
            Text(label, style: const TextStyle(color: yellow, fontWeight: FontWeight.w900)),
          ]),
        ));
      }
    }
    return rows;
  }
}

class _FullScreenRouteMap extends StatefulWidget {
  final List<LatLng> routePoints;
  final List<Marker> markers;
  final LatLng center;
  final String status;
  final bool nightMap;

  const _FullScreenRouteMap({
    required this.routePoints,
    required this.markers,
    required this.center,
    required this.status,
    required this.nightMap,
  });

  @override
  State<_FullScreenRouteMap> createState() => _FullScreenRouteMapState();
}

class _FullScreenRouteMapState extends State<_FullScreenRouteMap> {
  final MapController _controller = MapController();
  bool _nightMap = true;

  @override
  void initState() {
    super.initState();
    _nightMap = widget.nightMap;
    roadProNightMap.addListener(_syncMapTheme);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.routePoints.length < 2) return;
      _controller.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(widget.routePoints),
        padding: const EdgeInsets.all(64),
      ));
    });
  }

  void _syncMapTheme() {
    if (mounted) setState(() => _nightMap = roadProNightMap.value);
  }

  @override
  void dispose() {
    roadProNightMap.removeListener(_syncMapTheme);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    appBar: AppBar(
      backgroundColor: bg,
      title: const Text('ROTA · TAM EKRAN', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
      actions: [
        IconButton(
          tooltip: _nightMap ? 'Gündüz haritası' : 'Gece haritası',
          onPressed: () => roadProNightMap.value = !_nightMap,
          icon: Icon(_nightMap ? Icons.light_mode : Icons.dark_mode, color: yellow),
        ),
        IconButton(
          tooltip: 'Rotayı ekrana sığdır',
          onPressed: () => _controller.fitCamera(CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(widget.routePoints),
            padding: const EdgeInsets.all(64),
          )),
          icon: const Icon(Icons.fit_screen, color: yellow),
        ),
      ],
    ),
    body: Stack(children: [
      FlutterMap(
        mapController: _controller,
        options: MapOptions(initialCenter: widget.center, initialZoom: 13),
        children: [
          _nightMap
              ? ColorFiltered(
                  colorFilter: const ColorFilter.matrix(<double>[
                    0.42, 0, 0, 0, 0,
                    0, 0.45, 0, 0, 0,
                    0, 0, 0.58, 0, 0,
                    0, 0, 0, 1, 0,
                  ]),
                  child: TileLayer(
                    key: ValueKey('fullscreen-tiles-$_nightMap'),
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.roadpro.app',
                  ),
                )
              : TileLayer(
                  key: ValueKey('fullscreen-tiles-$_nightMap'),
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.roadpro.app',
                ),
          PolylineLayer(polylines: [Polyline(points: widget.routePoints, color: _nightMap ? const Color(0xFFFFB547) : const Color(0xFF1677FF), strokeWidth: 6)]),
          MarkerLayer(markers: widget.markers),
        ],
      ),
      Positioned(
        left: 12,
        right: 12,
        bottom: 16,
        child: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: const Color(0xEE171717), borderRadius: BorderRadius.circular(14), border: Border.all(color: yellow.withValues(alpha: .35))),
            child: Row(children: [
              const Icon(Icons.route, color: yellow),
              const SizedBox(width: 10),
              Expanded(child: Text(widget.status, style: const TextStyle(color: Colors.white, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Haritayı küçült',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.fullscreen_exit, color: yellow, size: 28),
              ),
            ]),
          ),
        ),
      ),
    ]),
  );
}

class _VehiclePosition {
  final String name;
  final double lat;
  final double lng;
  const _VehiclePosition(this.name, this.lat, this.lng);
}

class _DriverMapMarker extends StatelessWidget {
  final int number;
  final String name;
  final Color color;
  const _DriverMapMarker({required this.number, required this.name, required this.color});
  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: const Color(0xEE111111), borderRadius: BorderRadius.circular(7), border: Border.all(color: color, width: 1.2)),
        child: Text('$number. ARAÇ · $name', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900))),
      Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .20), border: Border.all(color: color, width: 2), boxShadow: [BoxShadow(color: color.withValues(alpha: .35), blurRadius: 10)]),
        alignment: Alignment.center, child: Text(initial, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 16))),
      Icon(Icons.navigation, color: color, size: 16),
    ]);
  }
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
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, RoadProPeer>>(
    valueListenable: RoadProBus.peers,
    builder: (context, peers, _) {
      final groupCode = RoadProBus.selectedGroupCode.value;
      final connected = RoadProBus.room != null;
      final drivers = peers.values.toList();
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            const Expanded(child: Header('SÜRÜCÜLERİM')),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.green.withValues(alpha: .14), borderRadius: BorderRadius.circular(20)),
              child: Text(connected ? 'Bağlı' : 'Bağlı değil', style: TextStyle(color: connected ? Colors.greenAccent : muted, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF242424), Color(0xFF171717)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(18), border: Border.all(color: yellow.withValues(alpha: .22)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .22), blurRadius: 14, offset: const Offset(0, 6))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(child: Text('Konvoya Sürücü Ekle', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                const Icon(Icons.person_add_alt_1, color: yellow),
              ]),
              const SizedBox(height: 6),
              const Text('Davet kodunu diğer sürücüyle paylaş. Sürücü aynı kodla gruba katılıp kendi adıyla telsize bağlanabilir.', style: TextStyle(color: muted, fontSize: 12, height: 1.35)),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: groupCode));
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Konvoy davet kodu kopyalandı. Diğer sürücüyle paylaşabilirsin.')));
                },
                style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 14)),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('+  SÜRÜCÜ EKLE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .4)),
              )),
              const SizedBox(height: 8),
              Row(children: [
                const Text('GRUP DAVET KODU', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.bold)),
                const Spacer(),
                SelectableText(groupCode, style: const TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 17)),
              ]),
            ]),
          ),
          const SizedBox(height: 18),
          Row(children: [
            const Expanded(child: Text('Konvoy üyeleri', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14))),
            Text('${drivers.length + (RoadProBus.myName.isNotEmpty ? 1 : 0)} sürücü', style: const TextStyle(color: yellow, fontSize: 11)),
          ]),
          const SizedBox(height: 8),
          if (RoadProBus.myName.isNotEmpty)
            _driverCard(context, RoadProBus.myName, 'Konvoy yöneticisi · Bu cihaz', true),
          ...RoadProBus.peers.value.entries.map((entry) => _driverCard(
                context,
                entry.value.name,
                'Konvoy üyesi · Canlı konum alınıyor',
                true,
                identity: entry.key,
              )),
          if (drivers.isEmpty && RoadProBus.myName.isEmpty)
            const EmptyPanel(Icons.directions_car_filled, 'Henüz sürücü görünmüyor', 'Diğer sürücüler aynı grup koduyla bağlandığında burada listelenecek.'),
          const SizedBox(height: 10),
          const Text('Not: Bu test sürümünde davet kodu oda kodudur. Gerçek yönetici onayı ve tek kullanımlık davet için sunucu tarafı üyelik sistemi gerekir.', style: TextStyle(color: muted, fontSize: 11, height: 1.35)),
        ],
      );
    },
  );

  Future<void> _showDriverActions(BuildContext context, String identity, String name) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('Bu sürücünün telefonuna dikkat çekme çağrısı gönderilsin mi? Sesli görüşme başlatılmaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('VAZGEÇ')),
          FilledButton.icon(
            onPressed: RoadProBus.room?.localParticipant == null ? null : () async {
              try {
                await RoadProBus.room!.localParticipant!.publishData(
                  utf8.encode(jsonEncode({
                    'target': identity,
                    'caller': RoadProBus.myName.isEmpty ? 'Bir konvoy sürücüsü' : RoadProBus.myName,
                    'sentAt': DateTime.now().toIso8601String(),
                  })),
                  reliable: true,
                  topic: 'roadpro-call',
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name çağrılıyor.')));
                }
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Çağrı gönderilemedi: $e')));
              }
            },
            style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black),
            icon: const Icon(Icons.notifications_active),
            label: const Text('ÇAĞIR'),
          ),
        ],
      ),
    );
  }

  Widget _driverCard(BuildContext context, String name, String subtitle, bool online, {String? identity}) =>
      InkWell(
        onTap: identity == null ? null : () => _showDriverActions(context, identity, name),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: .07)),
          ),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: yellow.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.directions_car_filled, color: yellow, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: muted, fontSize: 10)),
            ])),
            if (identity != null) ...[
              const Icon(Icons.chevron_right, color: yellow),
            ] else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: (online ? Colors.greenAccent : muted).withValues(alpha: .12), borderRadius: BorderRadius.circular(15)),
                child: Text(online ? 'Çevrimiçi' : 'Çevrimdışı', style: TextStyle(color: online ? Colors.greenAccent : muted, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
          ]),
        ),
      );
}

class GroupsScreen extends StatefulWidget {
  final VoidCallback onOpenRadio;
  const GroupsScreen({super.key, required this.onOpenRadio});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final TextEditingController _groupNameController = TextEditingController();
  final TextEditingController _joinCodeController = TextEditingController();

  @override
  void dispose() {
    _groupNameController.dispose();
    _joinCodeController.dispose();
    super.dispose();
  }

  String _newCode() => (10000 + Random.secure().nextInt(90000)).toString();

  Future<void> _createGroup() async {
    _groupNameController.clear();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Sürüş grubu oluştur'),
        content: TextField(
          controller: _groupNameController,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Grup adı',
            hintText: 'Örn. Hafta Sonu Konvoyu',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('VAZGEÇ')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, _groupNameController.text.trim()), child: const Text('OLUŞTUR')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final group = RoadProGroup(name.trim(), _newCode());
    RoadProBus.groups.value = [...RoadProBus.groups.value, group];
    RoadProBus.selectedGroupCode.value = group.code;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${group.name} oluşturuldu. Grup kodu: ${group.code}')),
      );
    }
  }

  Future<void> _joinGroup() async {
    _joinCodeController.clear();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Sürüş grubuna katıl'),
        content: TextField(
          controller: _joinCodeController,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 8,
          decoration: const InputDecoration(labelText: 'Grup kodu', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('VAZGEÇ')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, _joinCodeController.text.trim()), child: const Text('KATIL')),
        ],
      ),
    );
    if (code == null || code.trim().isEmpty) return;
    final cleanCode = code.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '').toLowerCase();
    RoadProBus.selectedGroupCode.value = cleanCode;
    final exists = RoadProBus.groups.value.any((g) => g.code.toLowerCase() == cleanCode);
    if (!exists) {
      RoadProBus.groups.value = [...RoadProBus.groups.value, RoadProGroup('Katıldığım grup', cleanCode)];
    } else {
      RoadProBus.groups.value = [...RoadProBus.groups.value];
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Grup kodu seçildi. Telsize bağlanarak gruba katılabilirsin.')));
    }
  }

  void _connectToGroup(RoadProGroup group) {
    RoadProBus.selectedGroupCode.value = group.code;
    RoadProBus.groups.value = [...RoadProBus.groups.value];
    widget.onOpenRadio();
    RoadProBus.connectGroupRequest.value++;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<RoadProGroup>>(
    valueListenable: RoadProBus.groups,
    builder: (context, groups, _) => ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Header('SÜRÜŞ GRUPLARIM'),
        const SizedBox(height: 8),
        const Text('Bir sürüş grubu oluştur, kodunu diğer sürücülerle paylaş ve aynı kodla telsiz odasına bağlanın.', style: TextStyle(color: muted, height: 1.4)),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, padding: const EdgeInsets.all(15)),
            onPressed: _createGroup,
            icon: const Icon(Icons.add_road),
            label: const Text('YENİ SÜRÜŞ GRUBU OLUŞTUR', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(height: 9),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _joinGroup,
            icon: const Icon(Icons.login),
            label: const Text('GRUP KODUYLA KATIL'),
            style: OutlinedButton.styleFrom(foregroundColor: yellow, padding: const EdgeInsets.all(14)),
          ),
        ),
        const SizedBox(height: 18),
        if (groups.isEmpty)
          const EmptyPanel(Icons.groups_2_outlined, 'Henüz sürüş grubu yok', 'Yeni grup oluşturabilir veya başka bir sürücünün grup koduyla katılabilirsin.'),
        ...groups.map((group) {
          final selected = RoadProBus.selectedGroupCode.value == group.code;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15), border: Border.all(color: selected ? yellow : Colors.white12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.groups_rounded, color: yellow, size: 27),
                const SizedBox(width: 10),
                Expanded(child: Text(group.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                if (selected) const Chip(label: Text('SEÇİLİ'), visualDensity: VisualDensity.compact, labelStyle: TextStyle(color: yellow, fontSize: 10)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                const Text('GRUP KODU  ', style: TextStyle(color: muted, fontSize: 11)),
                SelectableText(group.code, style: const TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 18)),
                const Spacer(),
                IconButton(tooltip: 'Kodu kopyala', onPressed: () async { await Clipboard.setData(ClipboardData(text: group.code)); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Grup kodu kopyalandı.'))); }, icon: const Icon(Icons.copy, color: yellow)),
              ]),
              const SizedBox(height: 5),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: () => _connectToGroup(group),
                style: FilledButton.styleFrom(backgroundColor: selected ? yellow : const Color(0xFF303030), foregroundColor: selected ? Colors.black : Colors.white),
                icon: const Icon(Icons.radio),
                label: const Text('BU GRUBUN TELSİZİNE BAĞLAN'),
              )),
            ]),
          );
        }),
        const SizedBox(height: 8),
        const ExpansionTile(
          leading: Icon(Icons.info_outline, color: yellow),
          title: Text('Grup sistemi hakkında'),
          childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
          children: [Text('Bu test sürümünde grup kodu LiveKit oda adını belirler. Grup üyeliği sunucu tarafında doğrulanmaz; kodu bilen kişiler bağlanabilir. Yönetici onayı, tek kullanımlık davet ve kalıcı grup yönetimi için güvenli bir backend henüz gereklidir. Oluşturulan grup listesi şu an uygulama açıkken cihaz belleğinde tutulur.', style: TextStyle(color: muted, height: 1.4))],
        ),
      ],
    ),
  );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool notifications = true;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Header('GÖRÜNÜM'),
      const SizedBox(height: 8),
      const Text('Harita görünümünü seç. Uygulamanın koyu arayüzü korunur; harita gündüz veya gece renklerine geçer.', style: TextStyle(color: muted, fontSize: 11, height: 1.4)),
      const SizedBox(height: 8),
      ValueListenableBuilder<bool>(
        valueListenable: roadProNightMap,
        builder: (context, isNight, _) => Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: () => roadProNightMap.value = true,
            icon: const Icon(Icons.dark_mode), label: const Text('GECE'),
            style: OutlinedButton.styleFrom(foregroundColor: isNight ? Colors.black : yellow, backgroundColor: isNight ? yellow : panel, side: BorderSide(color: isNight ? yellow : Colors.white24), padding: const EdgeInsets.symmetric(vertical: 13)),
          )),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(
            onPressed: () => roadProNightMap.value = false,
            icon: const Icon(Icons.light_mode), label: const Text('GÜNDÜZ'),
            style: OutlinedButton.styleFrom(foregroundColor: !isNight ? Colors.black : yellow, backgroundColor: !isNight ? yellow : panel, side: BorderSide(color: !isNight ? yellow : Colors.white24), padding: const EdgeInsets.symmetric(vertical: 13)),
          )),
        ]),
      ),
      const Divider(color: Colors.white12, height: 28),
      const Header('GİZLİLİK VE GÜVENLİK'),
      Container(
        margin: const EdgeInsets.only(top: 8, bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(Icons.verified_user_outlined, color: yellow), SizedBox(width: 8), Text('GİZLİLİK KONTROLLERİ', style: TextStyle(fontWeight: FontWeight.w800))]),
          const SizedBox(height: 6),
          const Text('Uygulama ses veya rota kaydı arşivlemez. Konum paylaşımını aşağıdan kapatabilirsin. Sistem izinlerini Android ayarlarından yönetebilirsin.', style: TextStyle(color: muted, fontSize: 11, height: 1.35)),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(
            onPressed: () async { await Geolocator.openAppSettings(); },
            icon: const Icon(Icons.settings, size: 17),
            label: const Text('TELEFON İZİNLERİNİ YÖNET'),
            style: OutlinedButton.styleFrom(foregroundColor: yellow, visualDensity: VisualDensity.compact),
          )),
        ]),
      ),
      ExpansionTile(
        leading: const Icon(Icons.no_photography_outlined, color: yellow),
        title: const Text('Ses ve rota kaydı'),
        subtitle: const Text('ROAD PRO içinde kayıt arşivi yok'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: const [Text('Uygulama telsiz sesini veya yolculuk rotasını dosya olarak kaydetmez. Hedef arama ve rota hesaplama için kullanılan harici servislerin kendi sunucu kayıt politikaları ROAD PRO tarafından kontrol edilemez.', style: TextStyle(color: muted, height: 1.4))],
      ),
      ExpansionTile(
        leading: const Icon(Icons.lock_outline, color: yellow),
        title: const Text('Uçtan uca şifreleme'),
        subtitle: const Text('Kapalı · güvenli sunucu kurulumu bekleniyor'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: const [Text('Şu an LiveKit aktarım şifrelemesi kullanılır. Grup üyeliğine bağlı uçtan uca anahtar dağıtımı bu test sürümünde uygulanmamıştır.', style: TextStyle(color: muted, height: 1.4))],
      ),
      ExpansionTile(
        leading: const Icon(Icons.admin_panel_settings_outlined, color: yellow),
        title: const Text('Grup yöneticisi onayı'),
        subtitle: const Text('Kapalı · sunucu yetkilendirmesi gerekli'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: const [Text('Bu sürümde grup kodunu bilen kullanıcı odaya katılabilir. Yönetici onayı ve tek kullanımlık süreli güvenlik kodu sonraki güvenli backend aşamasında uygulanacak.', style: TextStyle(color: muted, height: 1.4))],
      ),
      const SizedBox(height: 18),
      const Header('CANLI KONUM VE UYGULAMA'),
      ValueListenableBuilder<bool>(
        valueListenable: RoadProBus.locationSharing,
        builder: (context, enabled, _) => SwitchListTile(
          value: enabled,
          activeThumbColor: yellow,
          onChanged: (value) => RoadProBus.locationSharing.value = value,
          secondary: const Icon(Icons.my_location, color: yellow),
          title: const Text('Canlı konum paylaşımı'),
          subtitle: Text(enabled ? 'Açık · Aynı telsiz grubuna bağlandığında konum gönderilir' : 'Kapalı · Konumun diğer sürücülerle paylaşılmaz', style: const TextStyle(color: muted, fontSize: 11)),
        ),
      ),
      ValueListenableBuilder<Room?>(
        valueListenable: _roomConnectionNotifier,
        builder: (context, room, _) => ListTile(
          leading: Icon(room == null ? Icons.wifi_off : Icons.wifi, color: room == null ? muted : Colors.greenAccent),
          title: const Text('Canlı konum bağlantı durumu'),
          subtitle: Text(room == null ? 'Bağlı değil · Önce Telsiz sekmesinden sürüş grubu kodunla bağlan.' : 'Bağlı · Grup üyeleriyle canlı konum paylaşımı yapılabilir.', style: const TextStyle(color: muted, fontSize: 11)),
          trailing: Text(room == null ? 'BEKLİYOR' : 'BAĞLI', style: TextStyle(color: room == null ? muted : Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.bold)),
        ),
      ),
      SwitchListTile(
        value: notifications,
        activeThumbColor: yellow,
        onChanged: (value) => setState(() => notifications = value),
        secondary: const Icon(Icons.notifications_outlined, color: yellow),
        title: const Text('Bildirim tercihi'),
        subtitle: const Text('Arayüz tercihi · Anlık bildirim servisi henüz eklenmedi', style: TextStyle(color: muted, fontSize: 11)),
      ),
      const Divider(color: Colors.white12, height: 30),
      const ListTile(
        leading: Icon(Icons.info_outline, color: yellow),
        title: Text('ROAD PRO'),
        subtitle: Text('Sürüm 0.5.10 • Harita bağlantısı ve güvenlik kontrolleri', style: TextStyle(color: muted)),
      ),
    ],
  );
}

final ValueNotifier<Room?> _roomConnectionNotifier = ValueNotifier<Room?>(RoadProBus.room);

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

class _CompactStatusCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  const _CompactStatusCard({required this.icon, required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 76),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(11), border: Border.all(color: Colors.white10)),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: color, size: 19),
      const SizedBox(height: 4),
      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 8, fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900)),
    ]),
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
