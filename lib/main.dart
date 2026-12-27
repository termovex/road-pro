// Flutter SDK uyumluluğu: material.dart bu projede doğru Flutter UI paketidir.
// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'dart:io';
import 'dart:typed_data' as typed;
import 'package:flutter/material.dart';
import 'drive_route.dart';
import 'address_search.dart';
import 'driving_screen.dart';
import 'hold_to_talk.dart';
import 'convoy_monitor.dart';
import 'convoy_notice_speech.dart';
import 'convoy_presence.dart';
import 'offline_maps.dart';
import 'roadpro_location.dart';
import 'secure_convoy.dart';
import 'session_access.dart';
import 'package:permission_handler/permission_handler.dart' show Permission, PermissionActions;
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

const liveKitTokenServerId = 'roadpro-h8cs1q';
const defaultRoomName = 'road-pro-aile';

// Konvoy telsiz çağrı adları: ilk bağlanan ALFA, ardından NATO fonetik alfabesi.
const List<String> roadProCallsigns = <String>[
  'ALFA', 'BRAVO', 'CHARLIE', 'DELTA', 'ECHO', 'FOXTROT', 'GOLF', 'HOTEL',
  'INDIA', 'JULIETT', 'KILO', 'LIMA', 'MIKE', 'NOVEMBER', 'OSCAR', 'PAPA',
  'QUEBEC', 'ROMEO', 'SIERRA', 'TANGO', 'UNIFORM', 'VICTOR', 'WHISKEY',
  'X-RAY', 'YANKEE', 'ZULU',
];

String roadProCallsignFor(int number) {
  if (number <= 0) return 'ALFA';
  if (number <= roadProCallsigns.length) return roadProCallsigns[number - 1];
  final cycle = ((number - 1) ~/ roadProCallsigns.length) + 1;
  return '${roadProCallsigns[(number - 1) % roadProCallsigns.length]} $cycle';
}

class RoadProPeer {
  final String name;
  final double latitude;
  final double longitude;
  final DateTime updatedAt;
  final String vehicleType;
  final int driverNumber;
  final int convoyOrder;
  const RoadProPeer(this.name, this.latitude, this.longitude, this.updatedAt, {this.vehicleType = 'car', this.driverNumber = 0, this.convoyOrder = 0});
}

class RoadProRouteTarget {
  final String name;
  final double latitude;
  final double longitude;
  const RoadProRouteTarget(this.name, this.latitude, this.longitude);
}

class RoadProPlace {
  final String id;
  final String name;
  final String category;
  final double latitude;
  final double longitude;
  final String address;
  const RoadProPlace({required this.id, required this.name, required this.category, required this.latitude, required this.longitude, required this.address});
}


class RoadProPhoto {
  final String id;
  final typed.Uint8List bytes;
  final String sender;
  final DateTime sentAt;
  final String status;
  const RoadProPhoto({required this.id, required this.bytes, required this.sender, required this.sentAt, required this.status});

}

class _RoadProIncomingPhoto {
  final String sender;
  final int total;
  final Map<int, List<int>> chunks = {};
  _RoadProIncomingPhoto(this.sender, this.total);
}

class RoadProPhotos {
  static final ValueNotifier<List<RoadProPhoto>> items = ValueNotifier([]);
  static final ValueNotifier<int> unread = ValueNotifier(0);
  static final Map<String, _RoadProIncomingPhoto> _incoming = {};
  static const _historyKey = 'roadpro_photo_history';

  static int _generation = 0;

  // Only in-memory photo previews exist while the app session is active.
  // Clear the old persistent archive on launch and every privacy reset.
  static Future<void> clear() async {
    _generation++;
    items.value = [];
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    unread.value = 0;
    _incoming.clear();
    await RoadProBus.preferences?.remove(_historyKey);
    final documents = await getApplicationDocumentsDirectory();
    final temporary = await getTemporaryDirectory();
    for (final folder in [
      Directory('${documents.path}/roadpro_photos'),
      Directory('${temporary.path}/roadpro_session_photos'),
    ]) {
      if (await folder.exists()) {
        await folder.delete(recursive: true);
      }
    }
    await for (final file in temporary.list()) {
      final name = file.path.split(Platform.pathSeparator).last;
      if (file is File && RegExp(r'^roadpro_\d+\.jpg$').hasMatch(name)) {
        await file.delete();
      }
    }
  }

  static bool keepPreview(List<int> bytes, {required String sender,
      required String id, required String status, required int generation}) {
    if (generation != _generation || RoadProBus.room == null ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
      return false;
    }
    final record = RoadProPhoto(id: id, bytes: typed.Uint8List.fromList(bytes),
        sender: sender, sentAt: DateTime.now(), status: status);
    items.value = [record, ...items.value].take(20).toList();
    return true;
  }

  static void handlePacket(Map<String, dynamic> data) {
    final generation = _generation;
    if (RoadProBus.room == null) return;
    final id = data['id']?.toString() ?? '';
    final index = (data['index'] as num?)?.toInt() ?? -1;
    final total = (data['total'] as num?)?.toInt() ?? 0;
    if (id.isEmpty || index < 0 || total < 1 || total > 1000) return;
    final sender = data['sender']?.toString() ?? 'Bilinmeyen';
    final state = _incoming.putIfAbsent(id, () => _RoadProIncomingPhoto(sender, total));
    try {
      state.chunks[index] = base64Decode(data['chunk']?.toString() ?? '');
      if (state.chunks.length != state.total) return;
      final bytes = <int>[];
      for (var i = 0; i < state.total; i++) {
        final part = state.chunks[i];
        if (part == null) return;
        bytes.addAll(part);
      }
      _incoming.remove(id);
      final kept = keepPreview(bytes, sender: sender, id: id, status: 'Alındı', generation: generation);
      if (kept && generation == _generation) unread.value++;
    } catch (_) {
      _incoming.remove(id);
    }
  }

  static Future<void> send(List<int> bytes, {String? destinationIdentity}) async {
    final generation = _generation;
    final sendingRoom = RoadProBus.room;
    final participant = RoadProBus.room?.localParticipant;
    if (participant == null) throw Exception('Önce konvoy grubuna bağlan.');
    const chunkSize = 7000;
    final total = (bytes.length / chunkSize).ceil();
    final id = '${DateTime.now().microsecondsSinceEpoch}_${RoadProBus.myIdentity.hashCode.abs()}';
    for (var i = 0; i < total; i++) {
      if (generation != _generation || !identical(sendingRoom, RoadProBus.room)) return;
      final start = i * chunkSize;
      final end = min(start + chunkSize, bytes.length);
      final packet = jsonEncode({
        'id': id, 'index': i, 'total': total, 'sender': RoadProBus.myName,
        'chunk': base64Encode(bytes.sublist(start, end)),
      });
      await participant.publishData(
        utf8.encode(packet),
        reliable: true,
        destinationIdentities: destinationIdentity == null ? null : [destinationIdentity],
        topic: 'roadpro-photo',
      );
    }
    keepPreview(bytes, sender: RoadProBus.myName, id: id, status: 'Gönderildi', generation: generation);
  }
}

class RoadProGroup {
  final String name;
  final String code;
  const RoadProGroup(this.name, this.code);
}

class RoadProBus {
  static bool cleanupRequired = false;
  static Room? room;
  static String myName = '';
  static String myIdentity = '';
  static SharedPreferences? preferences;
  static int driverNumber = 1;
  static String vehicleType = 'car';
  static final ValueNotifier<bool> radioReady = ValueNotifier(false);
  static final ValueNotifier<bool> transmitting = ValueNotifier(false);
  static final ValueNotifier<bool> radioDucked = ValueNotifier(false);
  static final ValueNotifier<String> connectionStatus = ValueNotifier('BAĞLI DEĞİL');
  static Future<void> Function(bool)? talkAction;
  static Future<void> Function(String)? noticeAction;
  static String activeRoomName = '';
  static bool backgroundLocation = true;
  static String secureServer = '';
  static bool secureConnected = false;
  static RoadProRouteTarget? sharedTarget;
  static bool get canShareTarget => radioReady.value &&
      (convoyRoles[myIdentity] == 'LİDER' || convoyRoles[myIdentity] == null);

  static Future<bool> publishTarget(RoadProRouteTarget target) async {
    final active = room;
    final participant = active?.localParticipant;
    if (participant == null || !canShareTarget) return false;
    await participant.publishData(
      utf8.encode(jsonEncode({'name': target.name, 'lat': target.latitude, 'lng': target.longitude})),
      reliable: true, topic: 'roadpro-route',
    );
    if (!identical(active, room)) return false;
    sharedTarget = target;
    return true;
  }

  static bool drivingActive = false;
  static int convoyOrder = 0;
  static int distanceLimit = 500;
  static final ValueNotifier<String> convoyStatus = ValueNotifier('Konvoy bekleniyor');
  static final ValueNotifier<String> convoyAlert = ValueNotifier('');
  static Map<String, String> convoyRoles = {};
  static int get effectiveOrder => convoyOrder > 0 ? convoyOrder : driverNumber;

  static bool _speakersActive = false;
  static int _speechHolds = 0;
  static void updateRadioDuck() {
    radioDucked.value = transmitting.value || _speakersActive || _speechHolds > 0;
  }
  static void setSpeakersActive(bool active) {
    _speakersActive = active;
    updateRadioDuck();
  }
  static void beginSpeech() {
    _speechHolds++;
    updateRadioDuck();
  }
  static void endSpeech() {
    if (_speechHolds > 0) _speechHolds--;
    updateRadioDuck();
  }
  static final ValueNotifier<String?> incomingCall = ValueNotifier(null);
  static final ValueNotifier<Map<String, String>?> incomingConvoyNotice = ValueNotifier(null);
  static final ValueNotifier<int> incomingCallCancel = ValueNotifier(0);
  static Position? myPosition;
  static final ValueNotifier<Map<String, RoadProPeer>> peers = ValueNotifier({});
  static final ValueNotifier<Map<String, RoadProOnlineDriver>> onlineDrivers = ValueNotifier({});
  static final ValueNotifier<RoadProRouteTarget?> routeTarget = ValueNotifier(null);
  static Future<void> Function(bool)? resetConnection;
  static final ValueNotifier<String> selectedGroupCode = ValueNotifier('');
  static final ValueNotifier<int> connectGroupRequest = ValueNotifier(0);
  static final ValueNotifier<bool> locationSharing = ValueNotifier(true);
  static final ValueNotifier<List<RoadProGroup>> groups = ValueNotifier([]);
  static void clear({bool preserveRoute = false}) {
    room = null;
    activeRoomName = '';
    secureConnected = false;
    if (!preserveRoute) sharedTarget = null;
    convoyStatus.value = 'Konvoy bekleniyor';
    convoyAlert.value = '';
    convoyRoles = {};
    radioReady.value = false;
    transmitting.value = false;
    connectionStatus.value = 'BAĞLI DEĞİL';
    _speechHolds = 0;
    setSpeakersActive(false);
    myIdentity = '';
    myName = '';
    onlineDrivers.value = {};
    incomingCall.value = null;
    incomingConvoyNotice.value = null;
    incomingCallCancel.value++;
    _roomConnectionNotifier.value = null;
    myPosition = null;
    peers.value = {};
    if (!preserveRoute) routeTarget.value = null;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  RoadProBus.preferences = await SharedPreferences.getInstance();
  try { await RoadProPhotos.clear(); } catch (_) {
    RoadProBus.cleanupRequired = true;
  }
  final prefs = RoadProBus.preferences!;
  RoadProBus.secureServer = prefs.getString('roadpro_secure_server') ?? '';
  RoadProBus.backgroundLocation = prefs.getBool('roadpro_background_location') ?? true;
  final order = prefs.getInt('roadpro_convoy_order') ?? 0;
  RoadProBus.convoyOrder = order >= 0 && order <= 50 ? order : 0;
  final limit = prefs.getInt('roadpro_distance_limit') ?? 500;
  RoadProBus.distanceLimit = [300, 500, 1000, 2000].contains(limit) ? limit : 500;
  DriveRoute.cacheEnabled = false;
  await prefs.remove('roadpro_cache_route');
  await prefs.remove('roadpro_selected_group_code');
  await prefs.remove('roadpro_driver_number');
  await prefs.remove('roadpro_driver_number_locked');
  try {
    final dir = await getApplicationDocumentsDirectory();
    DriveRoute.cacheFile = File('${dir.path}/roadpro_last_route.json');
    await DriveRoute.clearCache();
    await OfflineMaps.load(prefs);
  } catch (_) {}

  RoadProBus.driverNumber = 1;
  RoadProBus.vehicleType = RoadProBus.preferences?.getString('roadpro_vehicle_type') ?? 'car';
  RoadProBus.selectedGroupCode.value = '';
  _startRoadProThemeClock();
  await LiveKitClient.initialize();
  runApp(const RoadProApp());
}

const yellow = Color(0xFFFFD400);
const bg = Color(0xFF090909);
const panel = Color(0xFF171717);
const muted = Color(0xFF9B9B9B);
// Harita görünümü: kullanıcı otomatik/gece/gündüz seçebilir.
final ValueNotifier<bool> roadProNightMap = ValueNotifier<bool>(true);
final ValueNotifier<String> roadProMapThemeMode = ValueNotifier<String>('auto');
Timer? _roadProThemeClock;

bool _isNightByLocalTime([DateTime? now]) {
  final time = now ?? DateTime.now();
  return time.hour >= 19 || time.hour < 7;
}

Future<void> setRoadProMapThemeMode(String mode) async {
  roadProMapThemeMode.value = mode;
  final night = mode == 'night' || (mode == 'auto' && _isNightByLocalTime());
  roadProNightMap.value = night;
  await RoadProBus.preferences?.setString('roadpro_map_theme_mode', mode);
}

void _startRoadProThemeClock() {
  final savedMode = RoadProBus.preferences?.getString('roadpro_map_theme_mode') ?? 'auto';
  roadProMapThemeMode.value = savedMode;
  roadProNightMap.value = savedMode == 'night' || (savedMode == 'auto' && _isNightByLocalTime());
  _roadProThemeClock?.cancel();
  _roadProThemeClock = Timer.periodic(const Duration(minutes: 1), (_) {
    if (roadProMapThemeMode.value == 'auto') {
      roadProNightMap.value = _isNightByLocalTime();
    }
  });
}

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

  Future<void> _enterRoadPro() async {
    final prefs = RoadProBus.preferences;
    final savedType = prefs?.getString('roadpro_vehicle_type');
    String? selected = savedType;
    selected ??= await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Araç türünü seç'),
        content: const Text('ROAD PRO haritasında hangi araç simgesi kullanılsın?'),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(ctx, 'car'),
            icon: const Icon(Icons.directions_car),
            label: const Text('OTOMOBİL'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, 'motorcycle'),
            icon: const Icon(Icons.two_wheeler),
            label: const Text('MOTOSİKLET'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    RoadProBus.vehicleType = selected;
    await prefs?.setString('roadpro_vehicle_type', selected);
    if (mounted) setState(() => _entered = true);
  }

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
          Container(width: 126, height: 126, decoration: BoxDecoration(
            color: yellow, borderRadius: BorderRadius.circular(32),
            border: Border.all(color: Colors.white.withValues(alpha: .22), width: 2),
            boxShadow: [BoxShadow(color: yellow.withValues(alpha: .28), blurRadius: 42, spreadRadius: 5)],
          ), alignment: Alignment.center,
            child: const Text('RP', style: TextStyle(color: Colors.black, fontSize: 56, fontWeight: FontWeight.w900, letterSpacing: -4))),
          const SizedBox(height: 28),
          const Text('ROAD PRO', style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: 4, shadows: [Shadow(color: yellow, blurRadius: 18)])),
          const SizedBox(height: 8),
          const Text('KONVOY • NAVİGASYON • TELSİZ', style: TextStyle(color: yellow, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.7)),
          const Spacer(),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 34), child: SizedBox(width: double.infinity, height: 56,
            child: FilledButton.icon(
              onPressed: _enterRoadPro,
              style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              icon: const Icon(Icons.login), label: const Text('GİRİŞ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            ))),
          if (RoadProBus.cleanupRequired) const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Eski fotoğraf dosyaları temizlenemedi. Girişten sonra yeşil sıfırlama düğmesini kullan.', textAlign: TextAlign.center, style: TextStyle(color: Colors.orangeAccent)),
          ),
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
    'CANLI HARİTA',
    'CANLI RADYO',
    'SÜRÜCÜLER',
    'NEON PHOTO',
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
                        await RoadProBus.resetConnection?.call(false);
                        RoadProBus.clear();
                        await RoadProPhotos.clear();
                        await DriveRoute.clearCache();
                      }
                    },
                    icon: const Icon(Icons.refresh, color: yellow),
                  ),
                  IconButton(
                    tooltip: 'Fabrika ayarlarına dön – tüm verileri sil',
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          backgroundColor: panel,
                          title: const Text('TÜM VERİLER KALICI OLARAK SİLİNSİN Mİ?'),
                          content: const Text('Telsiz kapanır; fotoğraflar, geçici rota ve konum, kanal kodu, oturum şifresi ve uygulama ayarları bu cihazdan silinir. Yeniden bağlanmak için kanal şifresi gerekir. İşlem geri alınamaz.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('VAZGEÇ')),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                              onPressed: () => Navigator.pop(dialogContext, true),
                              child: const Text('TÜMÜNÜ SİL'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true || !context.mounted) return;
                      // The modal blocks new joins/settings updates while clearing.
                      unawaited(showDialog<void>(
                        context: context, barrierDismissible: false,
                        builder: (_) => const PopScope(canPop: false, child: AlertDialog(
                          title: Text('Veriler temizleniyor'),
                          content: LinearProgressIndicator(),
                        )),
                      ));
                      try {
                      await RoadProBus.resetConnection?.call(true);
                      RoadProBus.clear();
                      await RoadProPhotos.clear();
                      MapScreen.clearAddressCache();
                      await RoadProBus.preferences?.clear();
                      DriveRoute.cacheEnabled = false;
                      await DriveRoute.clearCache();
                      await OfflineMaps.clear();
                      RoadProBus.cleanupRequired = false;
                      RoadProBus.backgroundLocation = true;
                      RoadProBus.secureServer = '';
                      RoadProBus.convoyOrder = 0;
                      RoadProBus.distanceLimit = 500;
                      RoadProBus.driverNumber = 1;
                      RoadProBus.vehicleType = 'car';
                      RoadProBus.myName = '';
                      RoadProBus.myIdentity = '';
                      RoadProBus.selectedGroupCode.value = '';
                      RoadProBus.groups.value = [];
                      RoadProBus.locationSharing.value = true;
                      roadProMapThemeMode.value = 'auto';
                      roadProNightMap.value = _isNightByLocalTime();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const EntryGate()),
                        (route) => false,
                      );
                      } catch (_) {
                        if (!context.mounted) return;
                        Navigator.of(context, rootNavigator: true).pop();
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Telsiz kapatıldı; bazı yerel veriler silinemedi. Yeşil düğme ile yeniden deneyin.'),
                        ));
                      }
                    },
                    icon: const Icon(Icons.delete_forever, color: Colors.greenAccent),
                  ),
                  if (!Platform.isIOS) IconButton(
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
                        await RoadProBus.resetConnection?.call(true);
                        await RoadProPhotos.clear();
                        await DriveRoute.clearCache();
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
          const MapScreen(),
          const LiveRadioScreen(),
          FriendsScreen(onOpenRadio: () => setState(() => tab = 0)),
          const NeonPhotoScreen(),
          const SettingsScreen(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() { tab = v; if (v == 4) RoadProPhotos.unread.value = 0; }),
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
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map, color: yellow),
              label: 'Harita',
            ),
            NavigationDestination(
              icon: Icon(Icons.library_music_outlined),
              selectedIcon: Icon(Icons.library_music, color: yellow),
              label: 'Radyo',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people, color: yellow),
              label: 'Sürücüler',
            ),
            NavigationDestination(
              icon: _PhotoNavIcon(selected: false),
              selectedIcon: _PhotoNavIcon(selected: true),
              label: 'Fotoğraf',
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




class _PhotoNavIcon extends StatelessWidget {
  final bool selected;
  const _PhotoNavIcon({required this.selected});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: RoadProPhotos.unread,
    builder: (context, count, _) => Stack(clipBehavior: Clip.none, children: [
      Icon(selected ? Icons.photo_camera : Icons.photo_camera_outlined, color: selected ? yellow : null),
      if (count > 0) Positioned(right: -8, top: -7, child: Container(
        padding: const EdgeInsets.all(3),
        constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
        child: Text(count > 9 ? '9+' : '$count', textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
      )),
    ]),
  );
}

class NeonPhotoScreen extends StatefulWidget {
  const NeonPhotoScreen({super.key});

  @override
  State<NeonPhotoScreen> createState() => _NeonPhotoScreenState();
}

class _NeonPhotoScreenState extends State<NeonPhotoScreen> {
  final ImagePicker _picker = ImagePicker();
  String? _selectedIdentity;
  bool _working = false;
  String? _message;

  Future<typed.Uint8List?> _chooseImage(ImageSource source) async {
    final picked = await _picker.pickImage(source: source, imageQuality: 88);
    if (picked == null) return null;
    final compressed = await FlutterImageCompress.compressWithFile(
      picked.path, quality: 68, minWidth: 1600, minHeight: 1600,
      format: CompressFormat.jpeg,
    );
    return compressed ?? await picked.readAsBytes();
  }

  Future<void> _pickAndSend(ImageSource source) async {
    if (_working) return;
    if (RoadProBus.room?.localParticipant == null) {
      setState(() => _message = 'Fotoğraf göndermek için önce konvoya bağlan.');
      return;
    }
    final sessionRoom = RoadProBus.room;
    final recipient = _selectedIdentity;
    final recipientConnection = RoadProBus.onlineDrivers.value[recipient]?.connectionId;
    try {
      final bytes = await _chooseImage(source);
      if (bytes == null || !mounted || !identical(sessionRoom, RoadProBus.room)) return;
      setState(() { _working = true; _message = 'Fotoğraf sıkıştırılıyor ve gönderiliyor…'; });
      if (recipient != null && (recipientConnection == null ||
          RoadProBus.onlineDrivers.value[recipient]?.connectionId != recipientConnection)) {
        setState(() { _selectedIdentity = null; _message = 'Seçilen sürücü artık çevrimiçi değil. Yeniden seçin.'; });
        return;
      }
      await RoadProPhotos.send(bytes, destinationIdentity: recipient);
      if (!mounted) return;
      setState(() => _message = recipient == null ? 'Fotoğraf tüm konvoy üyelerine gönderildi.' : 'Fotoğraf seçilen sürücüye gönderildi.');
    } catch (e) {
      if (mounted) setState(() => _message = 'Gönderilemedi: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _share(RoadProPhoto photo) async {
    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
      await Share.shareXFiles([XFile.fromData(photo.bytes, name: 'roadpro.jpg', mimeType: 'image/jpeg')], text: 'ROAD PRO • ${photo.sender}', sharePositionOrigin: origin);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Paylaşım açılamadı: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<RoadProPhoto>>(
      valueListenable: RoadProPhotos.items,
      builder: (context, photos, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF111820),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: .55)),
              boxShadow: [BoxShadow(color: const Color(0xFF00E5FF).withValues(alpha: .10), blurRadius: 18)],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.camera_alt, color: Color(0xFF00E5FF), size: 28),
                SizedBox(width: 10),
                Text('NEON PHOTO', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
              ]),
              const SizedBox(height: 8),
              const Text('Konvoyla fotoğraf paylaş • Kameradan çek veya galeriden seç', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              ValueListenableBuilder<Map<String, RoadProOnlineDriver>>(
                valueListenable: RoadProBus.onlineDrivers,
                builder: (context, peers, _) {
                  final valid = peers.keys.toList();
                  final selected = valid.contains(_selectedIdentity) ? _selectedIdentity : null;
                  return DropdownButtonFormField<String?>(
                    value: selected,
                    dropdownColor: panel,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Gönderilecek kişi',
                      labelStyle: const TextStyle(color: Colors.white70),
                      filled: true, fillColor: Colors.black26,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Tüm konvoy üyeleri')),
                      ...peers.entries.map((entry) => DropdownMenuItem<String?>(
                        value: entry.key, child: Text(entry.value.name),
                      )),
                    ],
                    onChanged: _working ? null : (value) => setState(() => _selectedIdentity = value),
                  );
                },
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: FilledButton.icon(
                  onPressed: _working ? null : () => _pickAndSend(ImageSource.camera),
                  style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: const Icon(Icons.camera_alt), label: const Text('FOTOĞRAF ÇEK'),
                )),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton.icon(
                  onPressed: _working ? null : () => _pickAndSend(ImageSource.gallery),
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF00E5FF), side: const BorderSide(color: Color(0xFF00E5FF)), padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: const Icon(Icons.photo_library), label: const Text('GALERİ'),
                )),
              ]),
              if (_working) const Padding(
                padding: EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(color: Color(0xFF00E5FF), backgroundColor: Colors.white12),
              ),
              if (_message != null) Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_message!, style: const TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
          const SizedBox(height: 22),
          Row(children: [
            const Expanded(child: Text('OTURUM FOTOĞRAFLARI', style: TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: 1.1))),
            Text('${photos.length} kayıt', style: const TextStyle(color: muted)),
          ]),
          const SizedBox(height: 10),
          if (photos.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
              child: const Column(children: [
                Icon(Icons.photo_library_outlined, size: 42, color: muted),
                SizedBox(height: 8),
                Text('Henüz fotoğraf yok', style: TextStyle(color: Colors.white70)),
                Text('Fotoğraflar yalnızca bu oturumda görünür; kalıcı arşiv tutulmaz.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12)),
              ]),
            )
          else
            ...photos.map((photo) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white10)),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(photo.bytes, width: 92, height: 92, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 92, height: 92, color: Colors.black26, child: const Icon(Icons.broken_image, color: muted))),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(photo.sender, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(photo.status, style: TextStyle(color: photo.status == 'Alındı' ? Colors.greenAccent : yellow, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('${photo.sentAt.day.toString().padLeft(2, '0')}.${photo.sentAt.month.toString().padLeft(2, '0')}.${photo.sentAt.year}  ${photo.sentAt.hour.toString().padLeft(2, '0')}:${photo.sentAt.minute.toString().padLeft(2, '0')}', style: const TextStyle(color: muted, fontSize: 11)),
                ])),
                IconButton(tooltip: 'WhatsApp veya başka uygulamayla paylaş', onPressed: () => _share(photo), icon: const Icon(Icons.share, color: Color(0xFF00E5FF))),
              ]),
            )),
        ],
      ),
    );
  }
}


class LiveRadioScreen extends StatefulWidget {
  const LiveRadioScreen({super.key});

  @override
  State<LiveRadioScreen> createState() => _LiveRadioScreenState();
}

class _LiveRadioScreenState extends State<LiveRadioScreen> {
  final AudioPlayer _player = AudioPlayer();
  final TextEditingController _searchController = TextEditingController();
  StreamSubscription<PlayerState>? _playerStateSubscription;
  Timer? _searchDebounce;
  List<Map<String, dynamic>> _stations = [];
  bool _loading = false;
  bool _playing = false;
  bool _worldwide = false;
  bool _loadingMore = false;
  int _offset = 0;
  String? _currentStationId;
  String _currentStationName = '';
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _playerStateSubscription = _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _playing = state == PlayerState.playing);
    });
    RoadProBus.radioDucked.addListener(_applyRadioVolume);
    _applyRadioVolume();
    _loadStations();
  }

  void _applyRadioVolume() {
    unawaited(_player.setVolume(RoadProBus.radioDucked.value ? .20 : 1.0).catchError((Object _) {}));
  }

  Future<void> _loadStations({bool loadMore = false}) async {
    if (!loadMore) _offset = 0;
    final requestId = ++_requestId;
    if (!mounted) return;
    setState(() { _loading = !loadMore; _loadingMore = loadMore; _error = null; });
    try {
      final query = <String, String>{
        'hidebroken': 'true',
        'order': 'clickcount',
        'reverse': 'true',
        'limit': '100',
        'offset': '$_offset',
      };
      if (!_worldwide) query['countrycode'] = 'TR';
      final term = _searchController.text.trim();
      if (term.isNotEmpty) query['name'] = term;
      final uri = Uri.https('de1.api.radio-browser.info', '/json/stations/search', query);
      final response = await http.get(uri, headers: {
        'User-Agent': 'ROAD-PRO/0.5 (internet radio directory)',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 18));
      if (response.statusCode != 200) throw Exception('Radyo kataloğu yanıtı: ${response.statusCode}');
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) throw Exception('Radyo kataloğu beklenmeyen yanıt verdi.');
      final results = decoded.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).where((station) {
        final name = (station['name'] ?? '').toString().trim();
        final stream = (station['url_resolved'] ?? station['url'] ?? '').toString().trim();
        final uri = Uri.tryParse(stream);
        return name.isNotEmpty && uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;
      }).toList();
      if (!mounted || requestId != _requestId) return;
      setState(() {
        if (loadMore) {
          final known = _stations.map((item) => item['stationuuid']).toSet();
          _stations = [..._stations, ...results.where((item) => !known.contains(item['stationuuid']))];
        } else {
          _stations = results;
        }
        _offset += 100;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() { _loading = false; _loadingMore = false; _error = 'Radyo listesi yüklenemedi. İnternet bağlantısını kontrol edip yeniden deneyin.'; });
    }
  }

  Future<void> _playStation(Map<String, dynamic> station) async {
    final id = (station['stationuuid'] ?? '').toString();
    if (_currentStationId == id && _playing) {
      await _player.stop();
      if (mounted) setState(() { _playing = false; _currentStationId = null; _currentStationName = ''; });
      return;
    }
    final stream = (station['url_resolved'] ?? station['url'] ?? '').toString();
    final uri = Uri.tryParse(stream);
    if (uri == null || uri.host.isEmpty || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bu istasyonun yayın adresi geçersiz.')));
      return;
    }
    if (Platform.isIOS && uri.scheme != 'https') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu istasyon güvenli HTTPS yayını sunmuyor. iPhone için başka bir istasyon seçin.')),
        );
      }
      return;
    }
    try {
      await _player.stop();
      if (mounted) setState(() { _playing = false; _currentStationId = id; _currentStationName = (station['name'] ?? 'Canlı radyo').toString(); });
      if (id.isNotEmpty) {
        // Radio-Browser click endpoint updates the public station directory statistics.
        unawaited(http.get(Uri.https('de1.api.radio-browser.info', '/json/url/$id'), headers: {'User-Agent': 'ROAD-PRO/0.5.22'}).timeout(const Duration(seconds: 8)).catchError((_) => http.Response('', 500)));
      }
      await _player.setVolume(RoadProBus.radioDucked.value ? .20 : 1.0);
      await _player.play(UrlSource(stream));
      if (mounted) setState(() => _playing = true);
    } catch (_) {
      if (!mounted) return;
      setState(() { _playing = false; _currentStationId = null; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Yayın açılamadı. İstasyon yayını kapalı veya bağlantısı değişmiş olabilir.')));
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 550), () => _loadStations());
  }

  @override
  void dispose() {
    RoadProBus.radioDucked.removeListener(_applyRadioVolume);
    _searchDebounce?.cancel();
    _searchController.dispose();
    _playerStateSubscription?.cancel();
    _player.dispose();
    super.dispose();
  }

  Widget _stationArtwork(Map<String, dynamic> station) {
    final iconUrl = (station['favicon'] ?? '').toString();
    return Container(
      width: 48, height: 48,
      decoration: BoxDecoration(color: const Color(0xFF292929), borderRadius: BorderRadius.circular(12), border: Border.all(color: yellow.withValues(alpha: .22))),
      clipBehavior: Clip.antiAlias,
      child: iconUrl.startsWith('http')
          ? Image.network(iconUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.radio, color: yellow))
          : const Icon(Icons.radio, color: yellow),
    );
  }

  Widget _stationCard(Map<String, dynamic> station) {
    final id = (station['stationuuid'] ?? '').toString();
    final name = (station['name'] ?? 'İsimsiz istasyon').toString();
    final country = (station['country'] ?? 'İnternet radyosu').toString();
    final codec = (station['codec'] ?? '').toString();
    final bitrate = (station['bitrate'] ?? '').toString();
    final active = _currentStationId == id && _playing;
    final details = [country, if (codec.isNotEmpty) codec.toUpperCase(), if (bitrate.isNotEmpty && bitrate != '0') '$bitrate kbps'].join(' • ');
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: active ? yellow.withValues(alpha: .65) : Colors.white10)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: _stationArtwork(station),
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        subtitle: Text(details.isEmpty ? 'Canlı internet yayını' : details, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 11)),
        trailing: IconButton(
          tooltip: active ? 'Durdur' : 'Dinle',
          onPressed: () => _playStation(station),
          style: IconButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black),
          icon: Icon(active ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 27),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF28220A), Color(0xFF171717)]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: yellow.withValues(alpha: .4)),
        ),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.graphic_eq, color: Colors.black, size: 30)),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('CANLI İNTERNET RADYOLARI', style: TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: .7)),
            SizedBox(height: 4),
            Text('Türkiye ve dünyadan yayınları ROAD PRO içinden dinle.', style: TextStyle(color: Colors.white70, fontSize: 12)),
          ])),
          IconButton(onPressed: () => _loadStations(), icon: const Icon(Icons.refresh, color: yellow)),
        ]),
      ),
      const SizedBox(height: 13),
      TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _loadStations(),
        decoration: InputDecoration(
          hintText: 'Radyo veya istasyon ara',
          prefixIcon: const Icon(Icons.search, color: yellow),
          suffixIcon: _searchController.text.isEmpty ? null : IconButton(onPressed: () { _searchController.clear(); _loadStations(); }, icon: const Icon(Icons.close)),
          filled: true, fillColor: panel,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: ChoiceChip(label: const Text('TÜRKİYE'), selected: !_worldwide, selectedColor: yellow, labelStyle: TextStyle(color: !_worldwide ? Colors.black : Colors.white, fontWeight: FontWeight.w900), onSelected: (_) { if (_worldwide) setState(() => _worldwide = false); _loadStations(); })),
        const SizedBox(width: 8),
        Expanded(child: ChoiceChip(label: const Text('DÜNYA'), selected: _worldwide, selectedColor: yellow, labelStyle: TextStyle(color: _worldwide ? Colors.black : Colors.white, fontWeight: FontWeight.w900), onSelected: (_) { if (!_worldwide) setState(() => _worldwide = true); _loadStations(); })),
      ]),
      const SizedBox(height: 12),
      if (_currentStationId != null)
        Container(
          margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFF28220A), borderRadius: BorderRadius.circular(13), border: Border.all(color: yellow.withValues(alpha: .45))),
          child: Row(children: [
            Icon(_playing ? Icons.equalizer : Icons.pause_circle_outline, color: yellow), const SizedBox(width: 9),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('ŞİMDİ ÇALIYOR', style: TextStyle(color: yellow, fontSize: 10, fontWeight: FontWeight.w900)), Text(_currentStationName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))])),
            IconButton(onPressed: () async { await _player.stop(); if (mounted) setState(() { _playing = false; _currentStationId = null; _currentStationName = ''; }); }, icon: const Icon(Icons.stop_circle, color: yellow, size: 30)),
          ]),
        ),
      Row(children: [const Expanded(child: Text('CANLI YAYINLAR', style: TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: .8))), Text('${_stations.length} istasyon', style: const TextStyle(color: muted, fontSize: 11))]),
      const SizedBox(height: 9),
      if (_loading) const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator(color: yellow))),
      if (_error != null) Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12)), child: Column(children: [Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)), const SizedBox(height: 8), OutlinedButton.icon(onPressed: _loadStations, icon: const Icon(Icons.refresh), label: const Text('TEKRAR DENE'))])),
      if (!_loading && _error == null && _stations.isEmpty) const Padding(padding: EdgeInsets.all(22), child: Text('Bu aramada istasyon bulunamadı.', textAlign: TextAlign.center, style: TextStyle(color: muted))),
      if (!_loading && _error == null) ..._stations.map(_stationCard),
      if (!_loading && _error == null && _stations.length >= 100) Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 10),
        child: OutlinedButton.icon(
          onPressed: _loadingMore ? null : () => _loadStations(loadMore: true),
          icon: _loadingMore ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: yellow)) : const Icon(Icons.expand_more),
          label: Text(_loadingMore ? 'YÜKLENİYOR...' : 'DAHA FAZLA İSTASYON YÜKLE'),
          style: OutlinedButton.styleFrom(foregroundColor: yellow, side: BorderSide(color: yellow.withValues(alpha: .5))),
        ),
      ),
      const SizedBox(height: 8),
      const Text('Radyo listesi Radio Browser topluluk kataloğundan alınır. Katalogda bulunan istasyonlar aranabilir; yayınların erişilebilirliği ve yayın hakları istasyon sağlayıcısına bağlıdır.', style: TextStyle(color: muted, fontSize: 10)),
    ],
  );
}

class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  Room? _room;
  SecureConvoySession? _secureSession;
  bool _connecting = false;
  bool _connected = false;
  bool _talking = false;
  bool _reconnecting = false;
  bool _wantConnection = false;
  bool _authorizing = false;
  final RoadProSessionAccess _access = RoadProSessionAccess();
  int _connectionEpoch = 0;
  Room? _pendingRoom;
  String? _sessionParticipantIdentity;
  String? _sessionParticipantRoom;
  final Set<String> _departedConnections = {};
  int _talkIntent = 0;
  int _retryCount = 0;
  String? _retryGroupCode;
  Future<void> _talkQueue = Future<void>.value();
  Timer? _reconnectTimer;
  final AudioPlayer _ringPlayer = AudioPlayer();
  bool _incomingDialogOpen = false;
  final TextEditingController _nameController =
      TextEditingController(text: 'Surucu-1');
  final TextEditingController _groupController =
      TextEditingController(text: RoadProBus.selectedGroupCode.value);
  dynamic _roomListener;
  StreamSubscription<Position>? _positionSubscription;
  Timer? _locationHeartbeatTimer;
  Timer? _convoyMonitorTimer;
  final _alertMonitor = ConvoyAlertMonitor();
  bool _remoteSpeaking = false;
  bool _speakerForced = false;
  DateTime? _lastTargetSync;
  Set<String> _staleVehicles = {};
  int _locationGeneration = 0;

  RoadProOnlineDriver _asOnlineDriver(RemoteParticipant participant) =>
      RoadProOnlineDriver(
        participant.sid,
        participant.name.trim().isEmpty ? 'Konvoy sürücüsü' : participant.name,
      );

  void _syncOnlineDrivers(Room room) {
    if (!mounted || !identical(_room, room) || !RoadProBus.radioReady.value) return;
    final previous = RoadProBus.onlineDrivers.value;
    final current = reconcileOnlineDrivers(previous, {
      for (final participant in room.remoteParticipants.values)
        if (!_departedConnections.contains(participant.sid))
          participant.identity: _asOnlineDriver(participant),
    });
    final remaining = retainOnlineLocations(RoadProBus.peers.value, previous, current);
    RoadProBus.convoyRoles.removeWhere((key, _) =>
        key != RoadProBus.myIdentity && !current.containsKey(key));
    if (remaining.length != RoadProBus.peers.value.length) {
      RoadProBus.peers.value = remaining;
    }
    RoadProBus.onlineDrivers.value = current;
  }

  void _onParticipantLeft(Room room, RemoteParticipant participant) {
    if (!mounted || !identical(_room, room)) return;
    final id = participant.identity;
    final previous = RoadProBus.onlineDrivers.value;
    _departedConnections.add(participant.sid);
    if (_departedConnections.length > 256) {
      _departedConnections.remove(_departedConnections.first);
    }
    // A late departure for an old connection must not remove its replacement.
    if (previous[id]?.connectionId != participant.sid) return;
    RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value)..remove(id);
    RoadProBus.convoyRoles.remove(id);
    RoadProBus.onlineDrivers.value = Map<String, RoadProOnlineDriver>.from(previous)..remove(id);
  }

  void _updateDriverDetails(RemoteParticipant participant, String name, String vehicleType) {
    final id = participant.identity;
    final current = RoadProBus.onlineDrivers.value;
    final driver = current[id];
    if (driver == null || driver.connectionId != participant.sid) return;
    RoadProBus.onlineDrivers.value = {
      ...current,
      id: driver.withDetails(name, vehicleType),
    };
  }

  Future<void> _publishPresence() async {
    final participant = _room?.localParticipant;
    if (participant == null || !RoadProBus.radioReady.value) return;
    try {
      await participant.publishData(
        utf8.encode(jsonEncode({
          'name': RoadProBus.myName,
          'vehicleType': RoadProBus.vehicleType,
        })),
        reliable: true, topic: 'roadpro-presence',
      );
    } catch (_) {}
  }

  void _updateConvoy() {
    final room = _room;
    if (room != null && RoadProBus.radioReady.value) {
      _syncOnlineDrivers(room);
      unawaited(_publishPresence());
    }
    final position = RoadProBus.myPosition;
    if (!_connected || !RoadProBus.locationSharing.value || position == null) {
      RoadProBus.convoyStatus.value = 'Konum paylaşımı bekleniyor';
      _alertMonitor.reset();
      _staleVehicles.clear();
      return;
    }
    final now = DateTime.now();
    final recentPeers = Map<String, RoadProPeer>.from(RoadProBus.peers.value)
      ..removeWhere((_, p) => now.difference(p.updatedAt) > const Duration(minutes: 5));
    if (recentPeers.length != RoadProBus.peers.value.length) RoadProBus.peers.value = recentPeers;
    final self = ConvoyVehicle(RoadProBus.myIdentity, RoadProBus.myName,
      RoadProBus.effectiveOrder, LatLng(position.latitude, position.longitude), position.timestamp);
    final snapshot = convoySnapshot(self, RoadProBus.peers.value.entries.map((e) => ConvoyVehicle(
      e.key, e.value.name, e.value.convoyOrder > 0 ? e.value.convoyOrder : (e.value.driverNumber > 0 ? e.value.driverNumber : 999),
      LatLng(e.value.latitude, e.value.longitude), e.value.updatedAt)), now);
    RoadProBus.convoyRoles = snapshot.roles;
    final groupTarget = RoadProBus.sharedTarget;
    if (groupTarget != null && snapshot.role == 'LİDER' &&
        (_lastTargetSync == null || now.difference(_lastTargetSync!) >= const Duration(seconds: 20))) {
      _lastTargetSync = now;
      unawaited(RoadProBus.publishTarget(groupTarget).then<void>((_) {}).catchError((Object _) {}));
    }
    final stale = snapshot.stale.toSet();
    final newlyStale = stale.difference(_staleVehicles);
    _staleVehicles = stale;
    if (newlyStale.isNotEmpty && RoadProBus.drivingActive) {
      RoadProBus.convoyAlert.value = '${newlyStale.join(', ')} konumu alınamıyor.';
    }
    if (stale.isEmpty && RoadProBus.convoyAlert.value.endsWith('konumu alınamıyor.')) {
      RoadProBus.convoyAlert.value = '';
    }
    final nearest = snapshot.nearest;
    final gap = nearest == null ? 'başka araç bekleniyor' : nearest >= 1000
      ? '${(nearest / 1000).toStringAsFixed(1)} km' : '${nearest.round()} m';
    if (nearest != null && nearest < RoadProBus.distanceLimit * .8 && RoadProBus.convoyAlert.value == 'Konvoy mesafesi açıldı.') {
      RoadProBus.convoyAlert.value = '';
    }
    final warning = snapshot.stale.isNotEmpty
      ? ' · ${snapshot.stale.length} araçtan konum yok'
      : (nearest != null && nearest >= RoadProBus.distanceLimit ? ' · MESAFE AÇIK' : '');
    RoadProBus.convoyStatus.value = '${snapshot.role} · ${snapshot.active} araç · $gap$warning';
    if (snapshot.role == 'BEKLENİYOR') RoadProBus.convoyStatus.value = 'GPS güncel değil · ${snapshot.active} araç';
    final valid = position.accuracy <= 35 && now.difference(position.timestamp) < const Duration(seconds: 15);
    final alerts = _alertMonitor.update(now: now, driving: RoadProBus.drivingActive && valid,
      nearest: nearest, limit: RoadProBus.distanceLimit.toDouble(), speed: valid ? position.speed : null);
    for (final alert in alerts) {
      if (alert == 'MESAFE') RoadProBus.convoyAlert.value = 'Konvoy mesafesi açıldı.';
      unawaited(_broadcastConvoyNotice(alert, silent: true));
    }
  }

  Future<void> _chooseAudioOutput() async {
    try {
      if (Platform.isAndroid) {
        await Permission.bluetoothConnect.request();
      }
      if (!mounted) return;
      final outputs = await Hardware.instance.audioOutputs();
      if (!mounted) return;
      await showModalBottomSheet<void>(context: context, builder: (sheet) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const ListTile(title: Text('Telsiz ses çıkışı')),
          ListTile(leading: const Icon(Icons.bluetooth_audio), title: const Text('Otomatik · Bluetooth / kulaklık'),
            onTap: () async {
              Navigator.pop(sheet);
              try {
                await Hardware.instance.setSpeakerphoneOn(false);
                if (mounted) setState(() => _speakerForced = false);
              } catch (_) {}
            }),
          ListTile(leading: const Icon(Icons.volume_up), title: const Text('Telefon hoparlörü'),
            onTap: () async {
              Navigator.pop(sheet);
              try {
                await Hardware.instance.setSpeakerphoneOn(true, forceSpeakerOutput: true);
                if (mounted) setState(() => _speakerForced = true);
              } catch (_) {}
            }),
          ...outputs.map((device) => ListTile(leading: const Icon(Icons.headset),
            title: Text(device.label.isEmpty ? device.deviceId : device.label),
            onTap: () async {
              Navigator.pop(sheet);
              try {
                await Hardware.instance.selectAudioOutput(device);
                if (mounted) setState(() => _speakerForced = false);
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Ses çıkışı değiştirilemedi. Telefon ses ayarlarını kontrol et.')));
                }
              }
            })),
        ]),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ses çıkışları alınamadı. Bluetooth ve telefon izinlerini kontrol et.')));
      }
    }
  }

  String get _roomName => 'roadpro-${_groupController.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '')}';

  @override
  void initState() {
    super.initState();
    _convoyMonitorTimer = Timer.periodic(const Duration(seconds: 5), (_) => _updateConvoy());
    RoadProBus.talkAction = _setTalking;
    RoadProBus.noticeAction = _broadcastConvoyNotice;
    RoadProBus.resetConnection = _handleResetSignal;
    RoadProBus.connectGroupRequest.addListener(_handleConnectGroupRequest);
    RoadProBus.selectedGroupCode.addListener(_syncSelectedGroupCode);
    RoadProBus.locationSharing.addListener(_onLocationSharingChanged);
    RoadProBus.incomingCall.addListener(_handleIncomingCall);
    RoadProBus.incomingCallCancel.addListener(_handleIncomingCallCancel);
    RoadProBus.incomingConvoyNotice.addListener(_handleIncomingConvoyNotice);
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
      _locationGeneration++;
      _positionSubscription?.cancel();
      _positionSubscription = null;
      _locationHeartbeatTimer?.cancel();
      _locationHeartbeatTimer = null;
      RoadProBus.myPosition = null;
      _alertMonitor.reset();
      RoadProBus.convoyStatus.value = 'Konum paylaşımı kapalı';
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
    } else if (_connected && _room != null) {
      unawaited(_startLocationSharing());
    }
  }

  Future<void> _handleResetSignal(bool wipeAccess) async {
    _connectionEpoch++;
    if (wipeAccess) {
      _access.reset();
      _sessionParticipantIdentity = null;
      _sessionParticipantRoom = null;
    }
    final pending = _pendingRoom;
    _pendingRoom = null;
    _wantConnection = false;
    _reconnectTimer?.cancel();
    _retryCount = 0;
    _retryGroupCode = null;
    RoadProBus.connectionStatus.value = 'BAĞLI DEĞİL';
    await _disconnect();
    try { await pending?.disconnect(); } catch (_) {}
    if (mounted) {
      if (wipeAccess) {
        _groupController.clear();
        RoadProBus.selectedGroupCode.value = '';
      }
      setState(() => _connecting = false);
    }
  }

  Future<bool> _requestChannelAccess() async {
    final generation = _access.generation;
    final epoch = _connectionEpoch;
    final expected = RoadProSessionAccess.normalize(_groupController.text);
    final server = RoadProBus.secureServer;
    var code = '';
    var phrase = '';
    _authorizing = true;
    try {
      final accepted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            final normalized = RoadProSessionAccess.normalize(code);
            final valid = normalized.isNotEmpty &&
                (expected.isEmpty || expected == normalized) &&
                (server.isEmpty || phrase.length >= 12);
            return AlertDialog(
              backgroundColor: panel,
              scrollable: true,
              title: const Text('KANAL ŞİFRESİ'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Bir kez gir; yeşil sıfırlama butonuna kadar oturum açık kalır.'),
                  const SizedBox(height: 12),
                  TextField(
                    autofocus: true,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Kanal kodu',
                      errorText: code.isNotEmpty && expected.isNotEmpty &&
                          expected != normalized ? 'Seçilen kanal kodu uyuşmuyor' : null,
                    ),
                    onChanged: (value) => updateDialog(() => code = value),
                  ),
                  if (server.isNotEmpty)
                    TextField(
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(labelText: 'Özel grup parolası'),
                      onChanged: (value) => updateDialog(() => phrase = value),
                    ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('VAZGEÇ')),
                FilledButton(onPressed: valid ? () => Navigator.pop(dialogContext, true) : null,
                    child: const Text('BAĞLAN')),
              ],
            );
          },
        ),
      );
      if (accepted != true || !mounted || !_access.isCurrent(generation) ||
          server != RoadProBus.secureServer || epoch != _connectionEpoch) {
        return false;
      }
      _access.authorize(code, server, phrase);
      _groupController.text = code.trim();
      RoadProBus.selectedGroupCode.value = code.trim();
      return true;
    } finally {
      _authorizing = false;
    }
  }

  Future<void> _connect() async {
    if (_connecting || _connected || _authorizing) return;
    final generation = _access.generation;
    final epoch = _connectionEpoch;
    if (!_access.allows(_groupController.text, RoadProBus.secureServer)) {
      final allowed = await _requestChannelAccess();
      if (!allowed || !mounted || (!_access.isCurrent(generation) || epoch != _connectionEpoch)) return;
    }
    if (!mounted || (!_access.isCurrent(generation) || epoch != _connectionEpoch)) return;
    _wantConnection = true;
    _reconnectTimer?.cancel();
    final requestedCode = _groupController.text.trim();
    if (_retryGroupCode != requestedCode) RoadProBus.sharedTarget = null;
    _retryGroupCode = requestedCode;
    final requestedRoom = _roomName;
    RoadProBus.connectionStatus.value = 'BAĞLANIYOR';
    RoadProBus.selectedGroupCode.value = _groupController.text.trim();
    setState(() {
      _connecting = true;
    });

    Room? candidate;
    try {
      final enteredName = _nameController.text.trim();
      final participantName = enteredName.isEmpty
          ? 'ROAD PRO ${DateTime.now().millisecondsSinceEpoch % 10000}'
          : enteredName;
      final identityBase = enteredName.isEmpty
          ? 'roadpro'
          : enteredName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '-');
      if (_sessionParticipantRoom != requestedRoom || _sessionParticipantIdentity == null) {
        final random = Random.secure();
        final nonce = List.generate(12, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        _sessionParticipantIdentity = '$identityBase-$nonce';
        _sessionParticipantRoom = requestedRoom;
      }
      var participantIdentity = _sessionParticipantIdentity!;
      final secureAddress = RoadProBus.secureServer;
      SecureConvoySession? secure;
      final Map<String, dynamic> data;
      if (secureAddress.isNotEmpty) {
        data = await SecureConvoySession.connect(secureAddress, _access.phrase, requestedRoom, participantName);
        participantIdentity = data['participantIdentity'] as String;
        secure = SecureConvoySession(SecureConvoySession.validateBase(secureAddress), data['session'] as String);
      } else {
      final response = await http.post(
        Uri.parse('https://cloud-api.livekit.io/api/v2/sandbox/connection-details'),
        headers: {
          'X-Sandbox-ID': liveKitTokenServerId,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'room_name': requestedRoom,
          'participant_identity': participantIdentity,
          'participant_name': participantName,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Token sunucusu yanıtı: ${response.statusCode}');
      }

      data = jsonDecode(response.body) as Map<String, dynamic>;
      }
      final serverUrl =
          (data['serverUrl'] ?? data['server_url'])?.toString();
      final token =
          (data['participantToken'] ?? data['participant_token'])?.toString();
      if (serverUrl == null || token == null) {
        throw Exception('Sunucu bağlantı bilgileri alınamadı.');
      }

      if (!mounted || !_wantConnection || (!_access.isCurrent(generation) || epoch != _connectionEpoch)) return;
      final room = Room();
      candidate = room;
      _pendingRoom = room;
      await room.connect(serverUrl, token);
      // Bağlanan cihaz, odadaki mevcut katılımcı sayısına göre sıradaki çağrı adını alır.
      // Eski 'Sürücü 1' kilidi kullanılmaz; böylece her yeni katılımcı farklı isim alır.
      await room.localParticipant?.setMicrophoneEnabled(false);
      if (!mounted || !_wantConnection || (!_access.isCurrent(generation) || epoch != _connectionEpoch)) {
        await room.disconnect();
        if (mounted && _access.isCurrent(generation) && epoch == _connectionEpoch) setState(() => _connecting = false);
        return;
      }
      RoadProBus.driverNumber = room.remoteParticipants.length + 1;
      _pendingRoom = null;
      _departedConnections.clear();
      _room = room;
      _secureSession = secure;
      RoadProBus.secureConnected = secure != null;
      _roomListener = room.createListener()
        ..on<DataReceivedEvent>((event) {
          if (identical(_room, room)) _onDataReceived(event);
        })
        ..on<ParticipantConnectedEvent>((event) {
          if (identical(_room, room)) {
            _departedConnections.remove(event.participant.sid);
            _syncOnlineDrivers(room);
            unawaited(_publishPresence());
          }
        })
        ..on<ParticipantDisconnectedEvent>((event) =>
            _onParticipantLeft(room, event.participant))
        ..on<RoomReconnectingEvent>((_) => _onRoomReconnecting(room))
        ..on<RoomReconnectedEvent>((_) => _onRoomReconnected(room))
        ..on<RoomDisconnectedEvent>((_) => unawaited(_onRoomDisconnected(room)))
        ..on<ActiveSpeakersChangedEvent>((event) {
          if (identical(_room, room)) {
            _remoteSpeaking = event.speakers.any((speaker) => speaker.identity != room.localParticipant?.identity);
            RoadProBus.setSpeakersActive(event.speakers.isNotEmpty);
          }
        });
      RoadProBus.room = room;
      RoadProBus.activeRoomName = requestedRoom;
      RoadProBus.radioReady.value = true;
      RoadProBus.connectionStatus.value = 'KONVOY BAĞLI';
      _retryCount = 0;
      _roomConnectionNotifier.value = room;
      RoadProBus.myName = roadProCallsignFor(RoadProBus.driverNumber);
      RoadProBus.myIdentity = participantIdentity;
      RoadProBus.peers.value = {};
      RoadProBus.onlineDrivers.value = {};
      _syncOnlineDrivers(room);
      unawaited(_publishPresence());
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
        _reconnecting = false;
      });
    } catch (e) {
      if (identical(_pendingRoom, candidate)) _pendingRoom = null;
      if (candidate != null) {
        if (identical(_room, candidate)) {
          await _disconnect(automatic: true);
        } else {
          try { await candidate.disconnect(); } catch (_) {}
        }
      }
      if (!mounted || (!_access.isCurrent(generation) || epoch != _connectionEpoch)) return;
      setState(() {
        _connecting = false;
        _connected = false;
      });
      RoadProBus.radioReady.value = false;
      RoadProBus.connectionStatus.value = 'BAĞLANTI YOK';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bağlantı kurulamadı: $e')),
      );
      if (_retryCount > 0) {
        _scheduleReconnect();
      } else if (RoadProBus.secureServer.isNotEmpty) {
        _access.reset();
      }
    }
  }

  void _onRoomReconnecting(Room room) {
    if (!mounted || !identical(_room, room)) return;
    RoadProBus.radioReady.value = false;
    RoadProBus.connectionStatus.value = 'YENİDEN BAĞLANIYOR';
    RoadProBus.peers.value = {};
    RoadProBus.onlineDrivers.value = {};
    RoadProBus.convoyRoles = {};
    _remoteSpeaking = false;
    RoadProBus.setSpeakersActive(false);
    unawaited(_setTalking(false));
    setState(() => _reconnecting = true);
  }

  void _onRoomReconnected(Room room) {
    if (!mounted || !identical(_room, room)) return;
    unawaited(_setTalking(false));
    RoadProBus.radioReady.value = true;
    RoadProBus.connectionStatus.value = 'KONVOY BAĞLI';
    _departedConnections.clear();
    _syncOnlineDrivers(room);
    unawaited(_publishPresence());
    setState(() => _reconnecting = false);
  }

  Future<void> _onRoomDisconnected(Room room) async {
    if (!mounted || !identical(_room, room)) return;
    await _disconnect(automatic: true);
    if (mounted && _wantConnection) _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (!_wantConnection || !mounted || _connected || _connecting) return;
    if (_retryCount >= 4) {
      RoadProBus.connectionStatus.value = 'BAĞLANTI YOK · TEKRAR DENE';
      return;
    }
    _retryCount++;
    RoadProBus.connectionStatus.value = 'YENİDEN BAĞLANIYOR';
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: 5 * _retryCount), () {
      if (mounted && _wantConnection && !_connected && !_connecting) {
        if (_groupController.text.trim() != _retryGroupCode) {
          _wantConnection = false;
          _retryCount = 0;
          RoadProBus.connectionStatus.value = 'BAĞLI DEĞİL';
          return;
        }
        unawaited(_connect());
      }
    });
  }

  void _onDataReceived(DataReceivedEvent event) {
    try {
      final participant = event.participant;
      final room = _room;
      if (participant == null || room == null || !RoadProBus.radioReady.value) return;
      final current = RoadProBus.onlineDrivers.value[participant.identity];
      if (current == null || current.connectionId != participant.sid) {
        // A join event may have arrived immediately before the first packet.
        _syncOnlineDrivers(room);
      }
      if (RoadProBus.onlineDrivers.value[participant.identity]?.connectionId != participant.sid) {
        return;
      }
      final data = jsonDecode(utf8.decode(event.data)) as Map<String, dynamic>;
      if (event.topic == 'roadpro-presence') {
        _updateDriverDetails(participant, data['name']?.toString() ?? '',
            data['vehicleType']?.toString() == 'motorcycle' ? 'motorcycle' : 'car');
        return;
      }
      if (event.topic == 'roadpro-convoy-notice') {
        final senderIdentity = participant.identity;
        if (senderIdentity == _room?.localParticipant?.identity) return;
        RoadProBus.incomingConvoyNotice.value = {
          'sender': data['sender']?.toString() ?? 'Konvoy sürücüsü',
          'status': data['status']?.toString() ?? 'MOLA',
        };
        return;
      }
      if (event.topic == 'roadpro-call') {
        final target = data['target']?.toString();
        final action = data['action']?.toString() ?? 'call';
        if (target == RoadProBus.myIdentity && action == 'cancel') {
          RoadProBus.incomingCall.value = null;
          RoadProBus.incomingCallCancel.value++;
        } else if (target == RoadProBus.myIdentity && action == 'call') {
          RoadProBus.incomingCall.value = data['caller']?.toString() ?? 'Bir konvoy sürücüsü';
        }
        return;
      }
      if (event.topic == 'roadpro-photo') {
        RoadProPhotos.handlePacket(data);
        return;
      }
      if (event.topic == 'roadpro-route') {
        final sender = participant.identity;
        final role = RoadProBus.convoyRoles[sender];
        if (role != null && role != 'LİDER') return;
        final lat = (data['lat'] as num).toDouble();
        final lng = (data['lng'] as num).toDouble();
        if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) return;
        final target = RoadProRouteTarget(data['name']?.toString() ?? 'Konvoy hedefi', lat, lng);
        RoadProBus.sharedTarget = target;
        final current = RoadProBus.routeTarget.value;
        if (current?.latitude != lat || current?.longitude != lng) RoadProBus.routeTarget.value = target;
        return;
      }
      if (event.topic != 'roadpro-location') return;
      final id = participant.identity;
      if (id == _room?.localParticipant?.identity) return;
      final lat = (data['lat'] as num).toDouble();
      final lng = (data['lng'] as num).toDouble();
      if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) return;
      final peer = RoadProPeer(
        data['name']?.toString() ?? id,
        lat, lng, DateTime.now(),
        vehicleType: data['vehicleType']?.toString() == 'motorcycle' ? 'motorcycle' : 'car',
        driverNumber: (data['driverNumber'] as num?)?.toInt() ?? 0,
        convoyOrder: (data['convoyOrder'] as num?)?.toInt() ?? 0,
      );
      final updated = Map<String, RoadProPeer>.from(RoadProBus.peers.value)..[id] = peer;
      RoadProBus.peers.value = updated;
      _updateDriverDetails(participant, peer.name, peer.vehicleType);
    } catch (_) {}
  }

  void _handleIncomingConvoyNotice() {
    final notice = RoadProBus.incomingConvoyNotice.value;
    if (!mounted || notice == null) return;
    RoadProBus.incomingConvoyNotice.value = null;
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _ConvoyNoticeDialog(
        sender: notice['sender'] ?? 'Konvoy sürücüsü',
        status: notice['status'] ?? 'MOLA',
      ),
    );
  }

  Future<void> _broadcastConvoyNotice(String status, {bool silent = false}) async {
    if (!RoadProBus.radioReady.value || !_connected || _room?.localParticipant == null) {
      if (silent || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bildirim göndermek için önce konvoy grubuna bağlan.')),
      );
      return;
    }
    try {
      await _room!.localParticipant!.publishData(
        utf8.encode(jsonEncode({
          'sender': RoadProBus.myName.isEmpty ? _nameController.text.trim() : RoadProBus.myName,
          'status': status,
          'sentAt': DateTime.now().toIso8601String(),
        })),
        reliable: true,
        topic: 'roadpro-convoy-notice',
      );
      if (mounted && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${status == 'ACİL' ? 'SESLİ UYARI' : status} bildirimi konvoy sürücülerine gönderildi.')),
        );
      }
    } catch (e) {
      if (mounted && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bildirim gönderilemedi: $e')),
        );
      }
    }
  }

  void _handleIncomingCallCancel() {
    if (!_incomingDialogOpen || !mounted) return;
    unawaited(_ringPlayer.stop());
    Navigator.of(context, rootNavigator: true).maybePop();
    _incomingDialogOpen = false;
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

  Future<void> _cancelCallDriver(String identity, String name) async {
    if (!_connected || _room?.localParticipant == null || !RoadProBus.onlineDrivers.value.containsKey(identity)) return;
    try {
      await _room!.localParticipant!.publishData(
        utf8.encode(jsonEncode({'target': identity, 'caller': RoadProBus.myName, 'action': 'cancel'})),
        reliable: true, topic: 'roadpro-call',
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name için çağrı iptal edildi.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('İptal gönderilemedi: $e')));
    }
  }

  Future<void> _callDriver(String identity, String name) async {
    if (!RoadProBus.onlineDrivers.value.containsKey(identity)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sürücü artık çevrimiçi değil.')));
      return;
    }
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
    final generation = ++_locationGeneration;
    final room = _room;

    if (Platform.isAndroid && RoadProBus.backgroundLocation && requestPermission) {
      try { await Permission.notification.request(); } catch (_) {}
    }
    var permission = await Geolocator.checkPermission();
    if (requestPermission && permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled || !mounted || generation != _locationGeneration || !identical(room, _room)) return;

    Future<void> publishPosition(Position position) async {
      if (!RoadProBus.locationSharing.value || !identical(room, _room) || generation != _locationGeneration || room?.localParticipant == null ||
          DateTime.now().difference(position.timestamp) > const Duration(seconds: 20) || !position.accuracy.isFinite || position.accuracy > 100) { return; }
      try {
        await _room!.localParticipant!.publishData(
          utf8.encode(jsonEncode({
            'name': RoadProBus.myName,
            'vehicleType': RoadProBus.vehicleType,
            'driverNumber': RoadProBus.driverNumber,
            'convoyOrder': RoadProBus.effectiveOrder,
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
    if (!mounted || generation != _locationGeneration || !identical(room, _room)) return;
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: roadProLocationSettings(background: RoadProBus.backgroundLocation, navigation: false),
    ).listen((position) {
      if (!RoadProBus.locationSharing.value || generation != _locationGeneration || !identical(room, _room)) return;
      RoadProBus.myPosition = position;
      // Harita ve mesafe listesi kendi GPS konumumuz değişince de yenilenir.
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
      unawaited(publishPosition(position));
    }, onError: (Object _) { RoadProBus.convoyStatus.value = 'GPS bağlantısı kesildi'; });

    try {
      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      if (!mounted || generation != _locationGeneration || !identical(room, _room)) return;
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

  Future<void> _disconnect({bool automatic = false}) async {
    if (!automatic) {
      _wantConnection = false;
      _retryCount = 0;
      _retryGroupCode = null;
      _reconnectTimer?.cancel();
    }
    _talkIntent++;
    _locationGeneration++;
    _alertMonitor.reset();
    _staleVehicles.clear();
    _departedConnections.clear();
    _remoteSpeaking = false;
    final room = _room;
    final secure = _secureSession;
    _secureSession = null;
    _room = null;
    RoadProBus.radioReady.value = false;
    RoadProBus.transmitting.value = false;
    RoadProBus.updateRadioDuck();
    _roomListener?.dispose();
    _roomListener = null;
    RoadProBus.clear(preserveRoute: automatic);
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _locationHeartbeatTimer?.cancel();
    _locationHeartbeatTimer = null;
    try { await room?.localParticipant?.setMicrophoneEnabled(false); } catch (_) {}
    try { await secure?.release(); } catch (_) {}
    try { await room?.disconnect(); } catch (_) {}
    if (!mounted) return;
    setState(() {
      _connected = false;
      _talking = false;
      _reconnecting = false;
    });
  }

  Future<void> _setTalking(bool value) {
    final room = _room;
    if (room == null || (value && (!RoadProBus.radioReady.value || !_connected))) {
      return Future<void>.value();
    }
    final intent = ++_talkIntent;
    final secure = _secureSession;
    _talkQueue = _talkQueue.then<void>((_) async {
      if (!mounted || !identical(_room, room) || intent != _talkIntent) return;
      if (value && !RoadProBus.radioReady.value) return;
      if (value && secure == null && _remoteSpeaking) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kanal meşgul. Konuşma bitince tekrar bas.')));
        return;
      }
      try {
        if (value && secure != null) {
          final allowed = await secure.acquire();
          if (!allowed) {
            if (mounted && intent == _talkIntent) {
              ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Kanal meşgul. Konuşma bitince tekrar bas.')));
            }
            return;
          }
          for (var i = 0; i < 15 && room.localParticipant?.permissions.canPublish != true; i++) {
            if (intent != _talkIntent || !identical(_room, room)) break;
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          if (!mounted || intent != _talkIntent || !identical(_room, room) || !RoadProBus.radioReady.value) {
            await secure.release();
            return;
          }
          if (room.localParticipant?.permissions.canPublish != true) {
            await secure.release();
            throw Exception('Mikrofon yayın izni alınamadı.');
          }
        }
        await room.localParticipant?.setMicrophoneEnabled(value);
        if (!value) await secure?.release();
        if (!mounted || !identical(_room, room)) return;
        // A release received during the async microphone request must win.
        if (intent != _talkIntent) {
          if (value) {
            await room.localParticipant?.setMicrophoneEnabled(false);
            await secure?.release();
          }
          return;
        }
        setState(() => _talking = value);
        RoadProBus.transmitting.value = value;
        RoadProBus.updateRadioDuck();
      } catch (e) {
        if (!mounted || !identical(_room, room)) return;
        // If muting cannot be confirmed, close the room instead of
        // leaving an unintentionally open microphone.
        try {
          await room.localParticipant?.setMicrophoneEnabled(false);
          await secure?.release();
        } catch (_) {
          await _disconnect();
        }
        if (!mounted) return;
        RoadProBus.transmitting.value = false;
        RoadProBus.updateRadioDuck();
        setState(() => _talking = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Mikrofon işlemi başarısız: $e')));
      }
    });
    return _talkQueue;
  }

  @override
  void dispose() {
    _wantConnection = false;
    _reconnectTimer?.cancel();
    _convoyMonitorTimer?.cancel();
    _locationGeneration++;
    _talkIntent++;
    RoadProBus.talkAction = null;
    RoadProBus.noticeAction = null;
    RoadProBus.resetConnection = null;
    _access.reset();
    _connectionEpoch++;
    final pending = _pendingRoom;
    if (pending != null) unawaited(pending.disconnect().catchError((Object _) {}));
    RoadProBus.connectGroupRequest.removeListener(_handleConnectGroupRequest);
    RoadProBus.selectedGroupCode.removeListener(_syncSelectedGroupCode);
    RoadProBus.locationSharing.removeListener(_onLocationSharingChanged);
    RoadProBus.incomingCall.removeListener(_handleIncomingCall);
    RoadProBus.incomingCallCancel.removeListener(_handleIncomingCallCancel);
    RoadProBus.incomingConvoyNotice.removeListener(_handleIncomingConvoyNotice);
    unawaited(_ringPlayer.stop());
    unawaited(_ringPlayer.dispose());
    _nameController.dispose();
    _groupController.dispose();
    _positionSubscription?.cancel();
    _locationHeartbeatTimer?.cancel();
    _roomListener?.dispose();
    RoadProBus.clear();
    final secure = _secureSession;
    if (secure != null) unawaited(secure.release().catchError((Object _) {}));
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
              final visibleGroups = groups;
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
                            label: const Text('KODU KOPYALA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                          ),
                        ]),
                      );
                    }),
                  ],
                ),
              );
            },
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
              RoadProHoldToTalk(
                enabled: _connected && !_reconnecting,
                onHold: (held) => unawaited(_setTalking(held)),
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
              value: _reconnecting ? 'Yeniden bağlanıyor' : (_connected ? 'Bağlı' : (_connecting ? 'Bağlanıyor' : 'Kapalı')),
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
          ListTile(
            leading: Icon(_speakerForced ? Icons.volume_up : Icons.bluetooth_audio, color: yellow),
            title: const Text('Bluetooth / ses çıkışı'),
            subtitle: Text(_speakerForced ? 'Telefon hoparlörü' : 'Otomatik / bağlı kulaklık'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _connected ? _chooseAudioOutput : null,
          ),
          ValueListenableBuilder<String>(valueListenable: RoadProBus.convoyStatus,
            builder: (context, status, child) => ListTile(
              leading: const Icon(Icons.groups, color: yellow),
              title: const Text('KONVOY DÜZENİ'),
              subtitle: Text(status),
            )),
          const Header('KONVOY SÜRÜCÜLERİ · ÇAĞIR'),
          const SizedBox(height: 7),
          ValueListenableBuilder<Map<String, RoadProOnlineDriver>>(
            valueListenable: RoadProBus.onlineDrivers,
            builder: (context, peers, _) {
              if (peers.isEmpty) return const Text('Çağırabileceğin başka sürücü henüz bağlı değil.', style: TextStyle(color: muted, fontSize: 12));
              return Column(children: peers.entries.map((entry) => Container(
                margin: const EdgeInsets.only(bottom: 7), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Icon(Icons.directions_car_filled, color: yellow), const SizedBox(width: 10),
                  Expanded(child: Text('${entry.value.name} · ${RoadProBus.convoyRoles[entry.key] ?? 'KONUM BEKLENİYOR'}', style: const TextStyle(fontWeight: FontWeight.w800))),
                  FilledButton.icon(
                    onPressed: _connected ? () => _callDriver(entry.key, entry.value.name) : null,
                    style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, visualDensity: VisualDensity.compact),
                    icon: const Icon(Icons.phone, size: 16), label: const Text('ÇAĞIR'),
                  ),
                  const SizedBox(width: 5),
                  OutlinedButton(
                    onPressed: _connected ? () => _cancelCallDriver(entry.key, entry.value.name) : null,
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent, side: const BorderSide(color: Colors.redAccent), visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 9)),
                    child: const Text('İPTAL ET', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                ]),
              )).toList());
            },
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('KONVOY HIZLI BİLDİRİMLERİ',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _ConvoyNoticeButton(
                      label: 'BENZİN', icon: Icons.local_gas_station,
                      color: const Color(0xFFD99A12),
                      onPressed: _connected && !_reconnecting ? () => _broadcastConvoyNotice('BENZİN') : null,
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: _ConvoyNoticeButton(
                      label: 'YEMEK', icon: Icons.restaurant,
                      color: const Color(0xFF238451),
                      onPressed: _connected && !_reconnecting ? () => _broadcastConvoyNotice('YEMEK') : null,
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: _ConvoyNoticeButton(
                      label: 'MOLA', icon: Icons.coffee,
                      color: const Color(0xFF287BC2),
                      onPressed: _connected && !_reconnecting ? () => _broadcastConvoyNotice('MOLA') : null,
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: _ConvoyNoticeButton(
                      label: 'SESLİ UYARI', icon: Icons.volume_up,
                      color: const Color(0xFFD32F2F),
                      onPressed: _connected && !_reconnecting ? () => _broadcastConvoyNotice('ACİL') : null,
                    )),
                  ],
                ),
                const SizedBox(height: 9),
                const Text('Seçtiğin bildirim aynı konvoy grubundaki diğer sürücülere gönderilir.',
                  style: TextStyle(color: muted, fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            RoadProBus.secureConnected
              ? 'Özel sunucu bağlı · grup parolası ve sunucu kontrollü tek konuşmacı yayın izni etkin.'
              : 'Test modu · eski token sunucusu. Konuşma sırası burada yalnızca cihazdaki ses algılamasıyla korunur. Özel sunucuyu Ayarlar bölümünden tanımla.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, fontSize: 11, height: 1.4),
          ),
        ],
      );
}

class _ConvoyNoticeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  const _ConvoyNoticeButton({
    required this.label, required this.icon, required this.color, required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 82,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        disabledBackgroundColor: color.withValues(alpha: .35),
        disabledForegroundColor: Colors.white70,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 25),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
          ),
        ],
      ),
    ),
  );
}

class _ConvoyNoticeDialog extends StatefulWidget {
  final String sender;
  final String status;
  const _ConvoyNoticeDialog({required this.sender, required this.status});

  @override
  State<_ConvoyNoticeDialog> createState() => _ConvoyNoticeDialogState();
}

class _ConvoyNoticeDialogState extends State<_ConvoyNoticeDialog>
    with SingleTickerProviderStateMixin {
  final FlutterTts _noticeTts = FlutterTts();
  late final AnimationController _blink = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 520),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    unawaited(_speakNotice());
  }

  Future<void> _speakNotice() async {
    try {
      await _noticeTts.setLanguage('tr-TR');
      await _noticeTts.setSpeechRate(0.43);
      await _noticeTts.setPitch(1.18);
      await _noticeTts.awaitSpeakCompletion(true);

      // Prefer a Turkish female voice when the device exposes voice metadata.
      final dynamic available = await _noticeTts.getVoices;
      if (available is List) {
        final voices = available.whereType<Map>().toList();
        bool isTurkish(Map voice) {
          final locale = (voice['locale'] ?? '').toString().toLowerCase().replaceAll('-', '_');
          return locale == 'tr_tr' || locale.startsWith('tr_');
        }
        final turkish = voices.where(isTurkish).toList();
        Map? selected;
        for (final voice in turkish) {
          final gender = (voice['gender'] ?? '').toString().toLowerCase();
          final name = (voice['name'] ?? '').toString().toLowerCase();
          if (gender.contains('female') || name.contains('female') || name.contains('woman')) {
            selected = voice;
            break;
          }
        }
        if (selected != null && selected['name'] != null && selected['locale'] != null) {
          await _noticeTts.setVoice({
            'name': selected['name'].toString(),
            'locale': selected['locale'].toString(),
          });
        }
      }

      final phrase = convoyNoticeSpeech(widget.status, widget.sender);
      if (!mounted) return;
      RoadProBus.beginSpeech();
      try {
        await _noticeTts.speak(phrase).timeout(const Duration(seconds: 20));
      } finally {
        RoadProBus.endSpeech();
      }
    } catch (_) {
      // Visual notification remains available if device TTS is unavailable.
    }
  }

  Color get _noticeColor {
    switch (widget.status.toUpperCase()) {
      case 'BENZİN': return const Color(0xFFD99A12);
      case 'VARIŞ':
      case 'YEMEK': return const Color(0xFF238451);
      case 'MESAFE':
      case 'DURDU':
      case 'ROTA DIŞI':
      case 'ACİL': return const Color(0xFFD32F2F);
      default: return const Color(0xFF287BC2);
    }
  }

  IconData get _noticeIcon {
    switch (widget.status.toUpperCase()) {
      case 'BENZİN': return Icons.local_gas_station;
      case 'VARIŞ': return Icons.flag;
      case 'YEMEK': return Icons.restaurant;
      case 'ROTA DIŞI': return Icons.alt_route;
      case 'MESAFE': return Icons.social_distance;
      case 'DURDU': return Icons.pause_circle;
      case 'ACİL': return Icons.volume_up;
      default: return Icons.coffee;
    }
  }

  @override
  void dispose() {
    unawaited(_noticeTts.stop());
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xFF171717),
    title: const Text('KONVOY BİLDİRİMİ',
      textAlign: TextAlign.center,
      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
    content: FadeTransition(
      opacity: Tween<double>(begin: .38, end: 1).animate(_blink),
      child: Container(
        width: 300,
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
        decoration: BoxDecoration(
          color: _noticeColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: _noticeColor.withValues(alpha: .45), blurRadius: 18)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_noticeIcon, color: Colors.white, size: 42),
            const SizedBox(height: 10),
            Text('${widget.sender} – ${widget.status == 'ACİL' ? 'SESLİ UYARI' : widget.status}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    ),
    actionsAlignment: MainAxisAlignment.center,
    actions: [
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black),
        child: const Text('TAMAM', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
    ],
  );
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  static void clearAddressCache() => _MapScreenState._addressSearch.clearCache();

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final TextEditingController _destinationController = TextEditingController();
  static final RoadProAddressSearch _addressSearch = RoadProAddressSearch();
  List<RoadProAddressResult> _addressResults = const [];
  bool _addressSearching = false;
  String _addressScope = 'nearby';
  String? _addressNotice;
  int _addressRequest = 0;
  final FlutterTts _tts = FlutterTts();
  final MapController _mapController = MapController();
  String _lastAutoCameraSignature = '';
  DateTime? _manualCameraUntil;
  bool _autoFollowConvoy = true;
  Timer? _peerExpiryTimer;
  int _tileRefreshKey = 0;
  List<LatLng> _routePoints = [];
  List<String> _instructions = [];
  DriveRoute? _driveRoute;
  int _routeRequest = 0;
  bool _drivingOpen = false;
  bool _routeLoading = false;
  bool _selectingMapTarget = false;
  bool _voiceInstructionsEnabled = true;
  String _routeStatus = 'Gideceğin yeri yazarak rota oluştur.';
  RoadProRouteTarget? _activeTarget;
  final Set<String> _activePlaceCategories = <String>{};
  List<RoadProPlace> _places = <RoadProPlace>[];
  bool _placesLoading = false;
  String? _placesError;
  bool _placesReloadQueued = false;

  @override
  void initState() {
    super.initState();
    RoadProBus.routeTarget.addListener(_onTargetChanged);
    roadProNightMap.addListener(_onMapThemeChanged);
    OfflineMaps.revision.addListener(_onMapThemeChanged);
    _peerExpiryTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_tts.setLanguage('tr-TR'));
    unawaited(_tts.setSpeechRate(0.48));
  }

  Future<void> _togglePlaceCategory(String category, bool selected) async {
    setState(() {
      if (selected) {
        _activePlaceCategories.add(category);
      } else {
        _activePlaceCategories.remove(category);
        _places = _places.where((place) => place.category != category).toList();
      }
    });
    if (selected) {
      if (_placesLoading) {
        _placesReloadQueued = true;
      } else {
        await _loadRoadsidePlaces();
      }
    }
  }

  Future<void> _loadRoadsidePlaces() async {
    if (_activePlaceCategories.isEmpty || _placesLoading) return;
    setState(() { _placesLoading = true; _placesError = null; });
    try {
      Position? position = RoadProBus.myPosition;
      if (position == null) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          throw Exception('Yakındaki yerleri göstermek için konum izni gerekli.');
        }
        if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Telefonun GPS konumunu aç.');
        position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
        RoadProBus.myPosition = position;
      }
      final lat = position.latitude;
      final lon = position.longitude;
      final blocks = <String>[];
      void add(String selector) {
        for (final type in ['node', 'way', 'relation']) {
          blocks.add('$type$selector(around:12000,$lat,$lon);');
        }
      }
      if (_activePlaceCategories.contains('fuel')) add('["amenity"="fuel"]');
      if (_activePlaceCategories.contains('food')) {
        for (final amenity in ['restaurant', 'cafe', 'fast_food', 'food_court']) {
          add('["amenity"="$amenity"]');
        }
      }
      if (_activePlaceCategories.contains('hospital')) {
        add('["amenity"="hospital"]');
        add('["healthcare"="hospital"]');
      }
      if (_activePlaceCategories.contains('lodging')) {
        for (final tourism in ['hotel', 'motel', 'guest_house', 'hostel', 'apartment', 'chalet', 'camp_site']) {
          add('["tourism"="$tourism"]');
        }
      }
      if (_activePlaceCategories.contains('mechanic')) {
        add('["shop"="car_repair"]');
        add('["amenity"="car_repair"]');
        add('["craft"="car_repair"]');
      }
      if (_activePlaceCategories.contains('police')) add('["amenity"="police"]["name"!~"jandarma|gendarmerie",i]');
      // Yalnızca adı açıkça jandarma/gendarmerie olarak etiketlenmiş kamuya açık birimler.
      if (_activePlaceCategories.contains('gendarmerie')) {
        add('["amenity"="police"]["name"~"jandarma|gendarmerie",i]');
        add('["office"="government"]["name"~"jandarma|gendarmerie",i]');
      }
      if (blocks.isEmpty) return;
      final query = '[out:json][timeout:25];(${blocks.join()} );out center tags;';
      final response = await http.post(
        Uri.parse('https://overpass-api.de/api/interpreter'),
        headers: {'User-Agent': 'ROAD-PRO/0.5', 'Accept': 'application/json'},
        body: {'data': query},
      ).timeout(const Duration(seconds: 35));
      if (response.statusCode != 200) throw Exception('Harita yerleri servisi yanıt vermedi (${response.statusCode}).');
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final elements = (decoded['elements'] as List<dynamic>? ?? const []);
      final found = <String, RoadProPlace>{};
      for (final raw in elements) {
        final element = raw as Map<String, dynamic>;
        final tags = (element['tags'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
        final name = (tags['name'] ?? tags['brand'] ?? tags['operator'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        final amenity = (tags['amenity'] ?? '').toString();
        final nameLower = name.toLowerCase();
        String category;
        if (amenity == 'fuel') {
          category = 'fuel';
        } else if (['restaurant', 'cafe', 'fast_food', 'food_court'].contains(amenity)) {
          category = 'food';
        } else if (amenity == 'hospital' || tags['healthcare'] == 'hospital') {
          category = 'hospital';
        } else if (['hotel', 'motel', 'guest_house', 'hostel', 'apartment', 'chalet', 'camp_site'].contains(tags['tourism'])) {
          category = 'lodging';
        } else if (tags['shop'] == 'car_repair' || amenity == 'car_repair' || tags['craft'] == 'car_repair') {
          category = 'mechanic';
        } else if (amenity == 'police' && (nameLower.contains('jandarma') || nameLower.contains('gendarmerie'))) {
          category = 'gendarmerie';
        } else if (amenity == 'police') {
          category = 'police';
        } else if ((tags['office'] == 'government') && (nameLower.contains('jandarma') || nameLower.contains('gendarmerie'))) {
          category = 'gendarmerie';
        } else {
          continue;
        }
        if (!_activePlaceCategories.contains(category)) continue;
        final centerData = element['center'] as Map<String, dynamic>?;
        final latitude = (element['lat'] ?? centerData?['lat']) as num?;
        final longitude = (element['lon'] ?? centerData?['lon']) as num?;
        if (latitude == null || longitude == null) continue;
        final addressParts = [tags['addr:street'], tags['addr:housenumber'], tags['addr:city']]
            .where((part) => part != null && part.toString().trim().isNotEmpty).map((part) => part.toString()).toList();
        final id = '${element['type']}/${element['id']}';
        found[id] = RoadProPlace(
          id: id, name: name, category: category,
          latitude: latitude.toDouble(), longitude: longitude.toDouble(),
          address: addressParts.join(' '),
        );
      }
      if (!mounted) return;
      setState(() {
        _places = found.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      });
    } catch (error) {
      if (mounted) setState(() => _placesError = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _placesLoading = false);
      if (mounted && _placesReloadQueued) {
        _placesReloadQueued = false;
        unawaited(_loadRoadsidePlaces());
      }
    }
  }

  IconData _placeIcon(String category) {
    switch (category) {
      case 'fuel': return Icons.local_gas_station;
      case 'food': return Icons.restaurant;
      case 'hospital': return Icons.local_hospital;
      case 'lodging': return Icons.hotel;
      case 'mechanic': return Icons.car_repair;
      case 'police': return Icons.local_police;
      default: return Icons.shield;
    }
  }

  Color _placeColor(String category) {
    switch (category) {
      case 'fuel': return const Color(0xFF63D471);
      case 'food': return const Color(0xFFFFB547);
      case 'hospital': return const Color(0xFFFF6B7A);
      case 'lodging': return const Color(0xFFB995FF);
      case 'mechanic': return const Color(0xFF8BC6FF);
      case 'police': return const Color(0xFF55B8FF);
      default: return const Color(0xFFB995FF);
    }
  }

  void _showPlaceDetails(RoadProPlace place) {
    showModalBottomSheet<void>(
      context: context, backgroundColor: panel, isScrollControlled: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(_placeIcon(place.category), color: _placeColor(place.category)), const SizedBox(width: 10), Expanded(child: Text(place.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),]),
          const SizedBox(height: 8),
          Text({'fuel':'Benzin istasyonu','food':'Yemek yeri','hospital':'Hastane','lodging':'Konaklama yeri','mechanic':'Araç tamircisi','police':'Kamuya açık polis birimi','gendarmerie':'Kamuya açık jandarma birimi'}[place.category] ?? 'Harita noktası', style: const TextStyle(color: muted, fontSize: 12)),
          if (place.address.isNotEmpty) ...[const SizedBox(height: 6), Text(place.address, style: const TextStyle(color: Colors.white70, fontSize: 12))],
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              final target = RoadProRouteTarget(place.name, place.latitude, place.longitude);
              _destinationController.text = place.name;
              _activeTarget = null;
              RoadProBus.routeTarget.value = target;
            },
            icon: const Icon(Icons.navigation), label: const Text('BURAYA GİT'),
            style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black),
          )),
        ]),
      )),
    );
  }

  Widget _placeFilters() {
    final categories = <String, String>{'fuel':'Benzin','food':'Yemek','hospital':'Hastane','lodging':'Konaklama','mechanic':'Tamirci','police':'Polis','gendarmerie':'Jandarma'};
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white.withValues(alpha: .08))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Expanded(child: Text('YOL ÜSTÜ NOKTALAR', style: TextStyle(color: yellow, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .8))), if (_placesLoading) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: yellow)), IconButton(visualDensity: VisualDensity.compact, tooltip: 'Noktaları yenile', onPressed: _placesLoading || _activePlaceCategories.isEmpty ? null : _loadRoadsidePlaces, icon: const Icon(Icons.refresh, color: yellow, size: 18))]),
        Wrap(spacing: 7, runSpacing: 3, children: categories.entries.map((entry) => FilterChip(
          selected: _activePlaceCategories.contains(entry.key),
          label: Row(mainAxisSize: MainAxisSize.min, children: [Icon(_placeIcon(entry.key), size: 15), const SizedBox(width: 5), Text(entry.value)]),
          onSelected: (value) => _togglePlaceCategory(entry.key, value),
          selectedColor: _placeColor(entry.key).withValues(alpha: .22),
          checkmarkColor: _placeColor(entry.key),
          labelStyle: TextStyle(color: _activePlaceCategories.contains(entry.key) ? _placeColor(entry.key) : Colors.white70, fontSize: 11, fontWeight: FontWeight.w700),
          side: BorderSide(color: _activePlaceCategories.contains(entry.key) ? _placeColor(entry.key) : Colors.white24),
          backgroundColor: const Color(0xFF202020),
        )).toList()),
        if (_activePlaceCategories.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text(_placesError ?? '${_places.length} nokta gösteriliyor · Yaklaşık 12 km çevre', style: TextStyle(color: _placesError == null ? muted : Colors.orangeAccent, fontSize: 10))),
        if (_activePlaceCategories.isNotEmpty && !_placesLoading && _places.isEmpty && _placesError == null) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Seçilen kategorilerde kayıt bulunamadı.', style: TextStyle(color: muted, fontSize: 10))),
      ]),
    );
  }

  void _onMapThemeChanged() {
    if (mounted) setState(() {});
  }

  // API anahtarı istemeyen OpenStreetMap standart döşemeleri kullanılır.
  // CARTO katmanları API KEY REQUIRED döndürdüğü için kaldırıldı.
  // Neon rota çizgisi harita döşemelerinden bağımsız çizilir.
  String _tileUrl(bool night) => OfflineMaps.url;

  Widget _buildMapTiles({required bool night, required Key key}) {
    final tiles = TileLayer(
      key: ValueKey('map-$key-${OfflineMaps.revision.value}'),
      urlTemplate: _tileUrl(night),
      tileProvider: OfflineMaps.enabled ? FileTileProvider() : null,
      userAgentPackageName: 'com.roadpro.app',
      maxZoom: 19,
    );
    if (!night) return tiles;
    // OSM'nin API anahtarı gerektirmeyen döşemelerini gece görünümüne dönüştür.
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        .34, 0, 0, 0, 0,
        0, .38, 0, 0, 0,
        0, 0, .52, 0, 10,
        0, 0, 0, 1, 0,
      ]),
      child: tiles,
    );
  }

  void _scheduleConvoyCamera(List<LatLng> visibleVehicles) {
    if (!_autoFollowConvoy || visibleVehicles.isEmpty) return;
    final manualUntil = _manualCameraUntil;
    if (manualUntil != null && DateTime.now().isBefore(manualUntil)) return;
    // Kamera her GPS paketinde titremesin; yaklaşık 10 metre ve üzeri
    // değişiklikte yeniden kadrajlanır.
    final signature = visibleVehicles
        .map((point) => '${point.latitude.toStringAsFixed(4)},${point.longitude.toStringAsFixed(4)}')
        .join('|');
    if (signature == _lastAutoCameraSignature) return;
    _lastAutoCameraSignature = signature;
    final snapshot = List<LatLng>.unmodifiable(visibleVehicles);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_autoFollowConvoy) return;
      final pauseUntil = _manualCameraUntil;
      if (pauseUntil != null && DateTime.now().isBefore(pauseUntil)) return;
      try {
        if (snapshot.length == 1) {
          _mapController.move(snapshot.first, 16.2);
        } else {
          _mapController.fitCamera(CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(snapshot),
            padding: const EdgeInsets.fromLTRB(68, 78, 68, 68),
            maxZoom: 16.2,
          ));
        }
      } catch (_) {
        // GPS noktaları üst üste geldiğinde mevcut kamera korunur.
      }
    });
  }

  void _onTargetChanged() {
    _addressRequest++;
    if (mounted) {
      setState(() {
        _addressSearching = false;
        _addressResults = const [];
        _addressNotice = null;
      });
    }
    final target = RoadProBus.routeTarget.value;
    if (target == null) {
      _destinationController.clear();
      if (mounted) {
        setState(() {
          _activeTarget = null;
          _routeRequest++;
          _driveRoute = null;
          _routePoints = [];
          _instructions = [];
          _routeLoading = false;
          _routeStatus = 'Gideceğin yeri yazarak rota oluştur.';
        });
      }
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

  Future<void> _shareMyLocationWithConvoy() async {
    if (RoadProBus.room?.localParticipant == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Önce Telsiz bölümünden konvoy grubuna bağlan.')));
      return;
    }
    if (!RoadProBus.locationSharing.value) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Canlı konum paylaşımı Ayarlar bölümünde kapalı.')));
      return;
    }
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Konum izni verilmedi.');
      }
      if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Telefonun GPS konumunu aç.');
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      RoadProBus.myPosition = position;
      await RoadProBus.room!.localParticipant!.publishData(
        utf8.encode(jsonEncode({
          'name': RoadProBus.myName,
          'vehicleType': RoadProBus.vehicleType,
          'driverNumber': RoadProBus.driverNumber,
          'convoyOrder': RoadProBus.effectiveOrder,
          'lat': position.latitude,
          'lng': position.longitude,
          'time': DateTime.now().toIso8601String(),
        })),
        reliable: true,
        topic: 'roadpro-location',
      );
      RoadProBus.peers.value = Map<String, RoadProPeer>.from(RoadProBus.peers.value);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Konumun konvoy sürücülerine gönderildi.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Konum gönderilemedi: $e')));
    }
  }

  void _onAddressInputChanged(String value) {
    _addressRequest++;
    setState(() {
      _addressResults = const [];
      _addressSearching = false;
      _addressNotice = null;
    });
  }

  void _setAddressScope(String scope) {
    if (_addressScope == scope) {
      return;
    }
    _addressRequest++;
    setState(() {
      _addressScope = scope;
      _addressResults = const [];
      _addressSearching = false;
      _addressNotice = null;
    });
  }

  Future<RoadProSearchArea> _getAddressSearchArea() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Yakınımda aramak için GPS hizmetini aç veya Türkiye Geneli seç.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Yakınımda aramak için konum izni ver veya Türkiye Geneli seç.');
    }
    final last = RoadProBus.myPosition;
    final position = last != null &&
        DateTime.now().difference(last.timestamp).abs() < const Duration(minutes: 1)
        ? last
        : await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 15),
            ),
          );
    return RoadProSearchArea.around(position.latitude, position.longitude);
  }

  Future<void> _searchAndCreateRoute() async {
    if (_addressSearching || _routeLoading) {
      return;
    }
    final query = _destinationController.text.trim();
    if (query.isEmpty) {
      setState(() => _addressNotice = 'İlçe, mahalle, cadde veya yer adı yazın.');
      return;
    }
    FocusScope.of(context).unfocus();
    final request = ++_addressRequest;
    setState(() {
      _addressSearching = true;
      _addressResults = const [];
      _addressNotice = _addressScope == 'nearby'
          ? 'Konumun alınıyor, yakın adresler aranacak...'
          : 'Adres aranıyor...';
    });
    try {
      final area = _addressScope == 'nearby' ? await _getAddressSearchArea() : null;
      if (!mounted || request != _addressRequest) {
        return;
      }
      if (area != null) {
        setState(() => _addressNotice = 'Yaklaşık 20 km çevrede adres aranıyor...');
      }
      final results = await _addressSearch.search(query, area: area, turkeyOnly: _addressScope == 'turkey');
      if (!mounted || request != _addressRequest) {
        return;
      }
      final broadOnly = RoadProAddressSearch.isStreetQuery(query) &&
          !results.any((result) => result.streetOrBuilding);
      setState(() {
        _addressResults = results;
        _addressNotice = results.isEmpty
            ? (area != null
                ? 'Yakınlarda eşleşme bulunamadı. Mahalle ve ilçe adını ekleyin, Türkiye Geneli seçin veya haritadan hedef belirleyin.'
                : 'Adres bulunamadı. Mahalle, cadde, ilçe ve ili virgülle ayırarak deneyin veya haritadan hedef seçin.')
            : broadOnly
                ? 'Tam cadde/sokak bulunamadı. Sonuçların ilçe veya il merkezi olabileceğini kontrol edin.'
                : (area != null
                    ? 'Yakın sonuçlar. Doğru adresi seçin; ardından rota hesaplanacak.'
                    : 'Doğru adresi seçin; ardından rota hesaplanacak.');
      });
    } catch (error) {
      if (mounted && request == _addressRequest) {
        setState(() => _addressNotice = 'Adres aranamadı: $error');
      }
    } finally {
      if (mounted && request == _addressRequest) {
        setState(() => _addressSearching = false);
      }
    }
  }

  Future<void> _selectAddressResult(RoadProAddressResult result) async {
    if (_routeLoading) {
      return;
    }
    _addressRequest++;
    setState(() {
      _addressResults = const [];
      _addressNotice = null;
      _addressSearching = false;
      _selectingMapTarget = false;
    });
    final target = RoadProRouteTarget(
      result.address, result.latitude, result.longitude,
    );
    _activeTarget = null;
    RoadProBus.routeTarget.value = target;
    try {
      await RoadProBus.publishTarget(target);
    } catch (_) {
      // Yerel rota grup bağlantısından bağımsız çalışır.
    }
  }

  Widget _addressSearchResults() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_addressNotice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 2, 5),
            child: Text(_addressNotice!, style: const TextStyle(
              color: Colors.white70, fontSize: 12, height: 1.35,
            )),
          ),
        for (final result in _addressResults)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Material(
              color: const Color(0xFF24282D),
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                leading: Icon(result.streetOrBuilding
                    ? Icons.location_on : Icons.place_outlined, color: yellow),
                title: Text(result.kind, style: const TextStyle(
                  color: yellow, fontSize: 12, fontWeight: FontWeight.w800,
                )),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Text(result.address, style: const TextStyle(
                    color: Colors.white, fontSize: 13, height: 1.35,
                  )),
                ),
                trailing: const Icon(Icons.alt_route, color: yellow),
                onTap: _routeLoading ? null : () => _selectAddressResult(result),
              ),
            ),
          ),
        if (_addressResults.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Adres verileri © OpenStreetMap katkıcıları · Nominatim',
                style: TextStyle(color: muted, fontSize: 10)),
          ),
      ],
    );
  }

  Future<void> _buildRoute(RoadProRouteTarget target, {required bool announce}) async {
    final request = ++_routeRequest;
    if (mounted) {
      setState(() {
        _routeLoading = true;
        _driveRoute = null;
        _routePoints = [];
        _instructions = [];
        _routeStatus = 'Konum alınıyor ve sürüş rotası hesaplanıyor...';
      });
    }
    try {
      Position? position = RoadProBus.myPosition;
      if (position == null || DateTime.now().difference(position.timestamp) > const Duration(seconds: 15)) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          throw Exception('Rota için cihaz konum izni gerekli. Telsiz kullanımı için bu izin gerekmez.');
        }
        if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Telefonun konum/GPS hizmetini aç.');
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
        );
        RoadProBus.myPosition = position;
      }
      final route = await DriveRoute.fetch(LatLng(position.latitude, position.longitude),
        LatLng(target.latitude, target.longitude), preferCache: OfflineMaps.enabled);
      if (!mounted || request != _routeRequest) return;
      _applyDrivingRoute(route);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && request == _routeRequest && route.points.length > 1) {
          _mapController.fitCamera(CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(route.points),
            padding: const EdgeInsets.all(42),
          ));
        }
      });
      if (announce && _voiceInstructionsEnabled && !_drivingOpen) {
        await _tts.speak('Rota oluşturuldu. Mesafe ${(route.distance / 1000).toStringAsFixed(1)} kilometre. Tahmini süre ${(route.duration / 60).round()} dakika.');
      }
    } catch (e) {
      if (mounted && request == _routeRequest) setState(() => _routeStatus = 'Rota hesaplanamadı: $e');
    } finally {
      if (mounted && request == _routeRequest) setState(() => _routeLoading = false);
    }
  }

  void _applyDrivingRoute(DriveRoute route) {
    if (!mounted) return;
    setState(() {
      _driveRoute = route;
      _routePoints = route.points;
      _instructions = route.steps.map((step) => step.instruction).toList();
      _routeStatus = '${(route.distance / 1000).toStringAsFixed(1)} km • yaklaşık ${(route.duration / 60).round()} dakika${route.fromCache ? ' · kayıtlı rota' : ''}';
    });
  }

  Future<void> _startDrivingNavigation() async {
    final route = _driveRoute;
    final target = _activeTarget;
    if (route == null || target == null || _drivingOpen) return;
    _drivingOpen = true;
    RoadProBus.drivingActive = true;
    final convoyAtStart = RoadProBus.activeRoomName;
    try { await _tts.stop(); } catch (_) {}
    if (!mounted) { RoadProBus.drivingActive = false; return; }
    try {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DrivingScreen(
        route: route,
        target: LatLng(target.latitude, target.longitude),
        targetName: target.name,
        nightMap: roadProNightMap,
        voiceEnabled: _voiceInstructionsEnabled,
        peerUpdates: RoadProBus.peers,
        targetUpdates: RoadProBus.routeTarget,
        targetChanged: () {
          final current = RoadProBus.routeTarget.value;
          return current != null && (current.latitude != target.latitude || current.longitude != target.longitude);
        },
        peerMarkers: () => RoadProBus.peers.value.values
          .where((p) => DateTime.now().difference(p.updatedAt) <= const Duration(seconds: 35))
          .map((p) => Marker(point: LatLng(p.latitude, p.longitude), width: 100, height: 64, rotate: true,
            child: _DriverMapMarker(number: p.driverNumber, name: p.name,
              color: const Color(0xFF37B7FF), vehicleType: p.vehicleType))).toList(),
        onReroute: (revised) {
          if (mounted && identical(_activeTarget, target)) _applyDrivingRoute(revised);
        },
        radioReady: RoadProBus.radioReady,
        transmitting: RoadProBus.transmitting,
        connectionStatus: RoadProBus.connectionStatus,
        convoyStatus: RoadProBus.convoyStatus,
        convoyAlert: RoadProBus.convoyAlert,
        backgroundLocation: RoadProBus.backgroundLocation && (!RoadProBus.radioReady.value || !RoadProBus.locationSharing.value),
        onTalk: (held) {
          final action = RoadProBus.talkAction;
          if (action != null) { unawaited(action(held)); }
        },
        onNotice: (status) {
          final action = RoadProBus.noticeAction;
          if (action != null && RoadProBus.radioReady.value) { unawaited(action(status)); }
        },
        onSpeechStart: RoadProBus.beginSpeech,
        onSpeechEnd: RoadProBus.endSpeech,
        onArrival: () async {
          final room = RoadProBus.room;
          if (room == null || convoyAtStart.isEmpty || RoadProBus.activeRoomName != convoyAtStart ||
              !RoadProBus.radioReady.value || !RoadProBus.locationSharing.value) {
            return;
          }
          try {
            await room.localParticipant?.publishData(utf8.encode(jsonEncode({
              'sender': RoadProBus.myName.isEmpty ? 'Konvoy sürücüsü' : RoadProBus.myName,
              'status': 'VARIŞ',
              'sentAt': DateTime.now().toIso8601String(),
            })), reliable: true, topic: 'roadpro-convoy-notice');
          } catch (_) {}
        },
        onDeviation: () async {
          // Notify the original convoy only, and respect location-sharing settings.
          final room = RoadProBus.room;
          if (room == null || convoyAtStart.isEmpty || RoadProBus.activeRoomName != convoyAtStart ||
              !RoadProBus.radioReady.value || !RoadProBus.locationSharing.value) {
            return;
          }
          try {
            await room.localParticipant?.publishData(utf8.encode(jsonEncode({
              'sender': RoadProBus.myName.isEmpty ? 'Konvoy sürücüsü' : RoadProBus.myName,
              'status': 'ROTA DIŞI',
              'sentAt': DateTime.now().toIso8601String(),
            })), reliable: true, topic: 'roadpro-convoy-notice');
          } catch (_) { /* driving guidance must continue independently */ }
        },
      ),
    ));
    } finally {
      _drivingOpen = false;
      RoadProBus.drivingActive = false;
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
    unawaited(RoadProBus.publishTarget(target).then<void>((_) {}).catchError((Object _) {}));
  }

  @override
  void dispose() {
    RoadProBus.routeTarget.removeListener(_onTargetChanged);
    roadProNightMap.removeListener(_onMapThemeChanged);
    OfflineMaps.revision.removeListener(_onMapThemeChanged);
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
      var vehicleColorIndex = 0;
      // Konvoydaki her araca ayrı, kolay ayırt edilen neon renk verilir.
      const driverColors = [
        Color(0xFF37B7FF), Color(0xFFFF9F43), Color(0xFFB388FF),
        Color(0xFFFF6B9A), Color(0xFF42D6C5), Color(0xFFFFD400),
        Color(0xFF7CFF6B), Color(0xFFFF4D4D), Color(0xFF4DFFF3),
        Color(0xFFFF70F0), Color(0xFF9DA7FF), Color(0xFFD7FF4D),
      ];
      if (me != null) {
        final myColor = driverColors[vehicleColorIndex++ % driverColors.length];
        markers.add(Marker(point: LatLng(me.latitude, me.longitude), width: 124, height: 76,
          child: _DriverMapMarker(number: RoadProBus.driverNumber, name: RoadProBus.myName.isEmpty ? 'BEN' : RoadProBus.myName, color: myColor, vehicleType: RoadProBus.vehicleType)));
      }
      for (final p in activePeers) {
        final fallbackNumber = vehicleNumber++;
        final color = driverColors[vehicleColorIndex++ % driverColors.length];
        markers.add(Marker(point: LatLng(p.latitude, p.longitude), width: 124, height: 76,
          child: _DriverMapMarker(number: p.driverNumber > 0 ? p.driverNumber : fallbackNumber, name: p.name, color: color, vehicleType: p.vehicleType)));
      }
      final target = RoadProBus.routeTarget.value;
      if (target != null) {
        markers.add(Marker(point: LatLng(target.latitude, target.longitude), width: 110, height: 60, child: const _MapPin(label: 'HEDEF', color: Colors.redAccent)));
      }
      for (final place in _places) {
        markers.add(Marker(
          point: LatLng(place.latitude, place.longitude), width: 46, height: 50,
          child: GestureDetector(
            onTap: () => _showPlaceDetails(place),
            child: Container(
              decoration: BoxDecoration(color: const Color(0xEE171717), shape: BoxShape.circle, border: Border.all(color: _placeColor(place.category), width: 2), boxShadow: [BoxShadow(color: _placeColor(place.category).withValues(alpha: .35), blurRadius: 10)]),
              child: Icon(_placeIcon(place.category), color: _placeColor(place.category), size: 22),
            ),
          ),
        ));
      }
      final vehicles = <_VehiclePosition>[];
      if (me != null) vehicles.add(_VehiclePosition('${RoadProBus.myName} (Ben)', me.latitude, me.longitude));
      for (final p in activePeers) { vehicles.add(_VehiclePosition(p.name, p.latitude, p.longitude)); }
      // Araçlar hareket ettikçe kadraj tüm konvoyu kapsayacak biçimde yenilenir.
      // Sürücü haritayı elle sürükler/zoom yaparsa 12 saniye müdahale edilmez.
      _scheduleConvoyCamera(points);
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
              onChanged: _onAddressInputChanged,
              onSubmitted: (_) => _searchAndCreateRoute(),
              decoration: const InputDecoration(hintText: 'Mahalle, cadde, sokak, ilçe, il', border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.only(left: 26, top: 8, bottom: 10)),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in (const {
                  'nearby': 'Yakınımda',
                  'turkey': 'Türkiye Geneli',
                  'world': 'Dünya',
                }).entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _addressScope == entry.key,
                    selectedColor: yellow,
                    labelStyle: TextStyle(color: _addressScope == entry.key ? Colors.black : Colors.white),
                    onSelected: (_) => _setAddressScope(entry.key),
                  ),
              ],
            ),
            Text(
              _addressScope == 'nearby'
                  ? 'Bulunduğun konumun yaklaşık 20 km çevresi'
                  : _addressScope == 'turkey'
                      ? '81 ilde arama: mahalle, sokak, ilçe ve il adını yaz.'
                      : 'Uluslararası arama: şehir ve ülke adını da yaz.',
              style: const TextStyle(color: muted, fontSize: 10),
            ),
            const SizedBox(height: 8),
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
          onPressed: _routeLoading || _addressSearching ? null : _searchAndCreateRoute,
          icon: _routeLoading || _addressSearching ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : const Icon(Icons.alt_route, size: 19),
          label: Text(_addressSearching ? 'ADRES ARANIYOR' : _routeLoading ? 'ROTA HAZIRLANIYOR' : 'ADRES ARA', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5)),
          style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        )),
        _addressSearchResults(),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _driveRoute != null && !_routeLoading && !_addressSearching && _addressResults.isEmpty ? _startDrivingNavigation : null,
          icon: const Icon(Icons.navigation, size: 17),
          label: const Text('NAVİGASYONU BAŞLAT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .4)),
          style: FilledButton.styleFrom(backgroundColor: _routePoints.length > 1 ? const Color(0xFF292929) : panel, foregroundColor: _routePoints.length > 1 ? yellow : muted, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
        )),
        if (_routePoints.isEmpty && (_routeStatus.startsWith('Rota hesaplanamadı') || _routeStatus.startsWith('Rota oluşturulamadı')))
          Padding(padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(_routeStatus, style: const TextStyle(color: Colors.redAccent, fontSize: 12))),
        if (_activeTarget != null && RoadProBus.radioReady.value) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: RoadProBus.canShareTarget ? () async {
              final target = _activeTarget;
              if (target == null) return;
              try {
                final sent = await RoadProBus.publishTarget(target);
                if (context.mounted && sent) {
                  ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Konvoy hedefi paylaşıldı.')));
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Konvoy hedefi gönderilemedi.')));
                }
              }
            } : null,
            icon: const Icon(Icons.flag_outlined),
            label: Text(RoadProBus.canShareTarget ? 'HEDEFİ KONVOYLA PAYLAŞ' : 'HEDEFİ LİDER PAYLAŞIR'),
          ),
        ],
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: _shareMyLocationWithConvoy,
          icon: const Icon(Icons.my_location, size: 18),
          label: const Text('KONUMUMU KONVOYLA PAYLAŞ', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: .25)),
          style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB66CFF), side: const BorderSide(color: Color(0xFF9B4DFF)), padding: const EdgeInsets.symmetric(vertical: 12)),
        )),
        const SizedBox(height: 12),
        _neonConvoyBanner(),
        const SizedBox(height: 14),
        Row(children: [
          const Expanded(child: Text('KONVOY TAKİBİ', style: TextStyle(color: yellow, fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 12))),
          Text('${vehicles.length} sürücü', style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        _placeFilters(),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: .10)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 18, offset: const Offset(0, 7))]),
          child: SizedBox(height: 330, child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(initialCenter: center, initialZoom: points.length > 1 ? 13 : 6, maxZoom: 19, onPositionChanged: (_, hasGesture) { if (hasGesture) _manualCameraUntil = DateTime.now().add(const Duration(seconds: 12)); }, onTap: (_, point) {
                  if (_selectingMapTarget) {
                    _selectMapTarget(point);
                  } else {
                    // Telefon ve tablette haritanın boş alanına dokununca tam ekran açılır.
                    _openFullScreenMap(markers, center);
                  }
                }),
                children: [
                  _buildMapTiles(night: roadProNightMap.value, key: ValueKey('map-tiles-$_tileRefreshKey-${roadProNightMap.value}')),
                  if (_routePoints.length > 1) PolylineLayer(polylines: [
                    Polyline(points: _routePoints, color: const Color(0xFF2196F3).withValues(alpha: .22), strokeWidth: 22),
                    Polyline(points: _routePoints, color: const Color(0xFF164BA3).withValues(alpha: .48), strokeWidth: 14),
                    Polyline(points: _routePoints, color: const Color(0xFF2585FF), strokeWidth: 5.5),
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
                Material(color: const Color(0xDD171717), borderRadius: BorderRadius.circular(12), child: IconButton(tooltip: _autoFollowConvoy ? 'Araç takibini kapat' : 'Araçları takip et', onPressed: () { setState(() { _autoFollowConvoy = !_autoFollowConvoy; _manualCameraUntil = null; _lastAutoCameraSignature = ''; }); if (_autoFollowConvoy) _scheduleConvoyCamera(points); }, icon: Icon(Icons.center_focus_strong, color: _autoFollowConvoy ? Colors.greenAccent : yellow))),
                const SizedBox(width: 5),
                Material(color: const Color(0xDD171717), borderRadius: BorderRadius.circular(12), child: IconButton(tooltip: 'Haritayı yenile', onPressed: () => setState(() => _tileRefreshKey++), icon: const Icon(Icons.refresh, color: yellow))),
                const SizedBox(width: 6),
                Material(color: const Color(0xDD171717), borderRadius: BorderRadius.circular(12), child: IconButton(tooltip: 'Tam ekran (haritaya da dokunabilirsin)', onPressed: () => _openFullScreenMap(markers, center), icon: const Icon(Icons.fullscreen, color: yellow))),
              ])),
              if (_routePoints.length < 2 && vehicles.isEmpty)
                Positioned(left: 12, right: 12, bottom: 12, child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xDD101010), borderRadius: BorderRadius.circular(12)), child: const Text('Konvoy konumları ve oluşturduğun rota burada canlı görünecek.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11)))),
            ]),
          )),
        ),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(child: Row(children: [const Icon(Icons.directions_car, color: yellow, size: 15), const SizedBox(width: 5), Expanded(child: Text(RoadProBus.myName.isEmpty ? 'ALFA · Sen' : '${RoadProBus.myName} · Sen', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis))])),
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
          ]),
        ),
        const SizedBox(height: 9),
        if (_routePoints.length > 1) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withValues(alpha: .08))),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                SizedBox(
                  width: 210,
                  child: Text(
                    _instructions.isNotEmpty
                        ? '${_instructions.length} adım · Rota sesli bildirimi'
                        : 'Rota sesli bildirimi',
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_voiceInstructionsEnabled ? Icons.volume_up : Icons.volume_off, color: _voiceInstructionsEnabled ? yellow : muted, size: 20),
                  const SizedBox(width: 6),
                  Text(_voiceInstructionsEnabled ? 'Açık' : 'Kapalı', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  Switch.adaptive(
                    value: _voiceInstructionsEnabled,
                    activeColor: yellow,
                    onChanged: (enabled) {
                      setState(() => _voiceInstructionsEnabled = enabled);
                      if (enabled) {
                        if (_instructions.isNotEmpty) _speakInstructions();
                      } else {
                        unawaited(_tts.stop());
                      }
                    },
                  ),
                ]),
              ],
            ),
          ),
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
        const Text('Harita verileri © OpenStreetMap katkıcıları. Polis/jandarma işaretleri yalnızca kamuya açık birim kayıtlarıdır; canlı denetim veya devriye konumu değildir.', style: TextStyle(color: muted, fontSize: 10, height: 1.4)),
      ]);
    },
  );

  Widget _neonConvoyBanner() => Align(
        alignment: Alignment.center,
        child: SizedBox(
          width: MediaQuery.sizeOf(context).width * .5,
          child: Container(
        height: 88,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF9B4DFF).withValues(alpha: .65), width: 1.2),
          boxShadow: [BoxShadow(color: const Color(0xFF8A2EFF).withValues(alpha: .20), blurRadius: 18, spreadRadius: 1)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/images/roadpro_neon_convoy.png', fit: BoxFit.cover),
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.bottomLeft, end: Alignment.topRight,
              colors: [Colors.black.withValues(alpha: .76), Colors.transparent, Colors.black.withValues(alpha: .08)],
              stops: const [0, .48, 1],
            ))),
            const Positioned(left: 14, bottom: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('NEON KONVOY', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 1.0, shadows: [Shadow(color: Color(0xFF9B4DFF), blurRadius: 8)])),
              SizedBox(height: 3),
              Text('ÜÇLÜ ROTA GÖRÜNÜMÜ', style: TextStyle(color: Color(0xFFE2C8FF), fontSize: 8, fontWeight: FontWeight.w500, letterSpacing: 1.1)),
            ])),
            Positioned(right: 10, top: 10, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .58), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFB65CFF).withValues(alpha: .7))),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.bolt, color: Color(0xFFD7A6FF), size: 13), SizedBox(width: 4), Text('LIVE STYLE', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .8))]),
            )),
          ]),
        ),
          ),
        ),
      );

  Widget _routeInfoRow(String label, String value) => Row(children: [
    Expanded(child: Text(label, style: const TextStyle(color: muted, fontSize: 12))),
    Text(value, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
  ]);

  Widget _mapThemeButton(BuildContext context, {required bool night}) {
    final selected = roadProNightMap.value == night;
    return OutlinedButton.icon(
      onPressed: () => setRoadProMapThemeMode(night ? 'night' : 'day'),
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
    OfflineMaps.revision.addListener(_syncMapTheme);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fitContent();
    });
  }

  void _fitContent() {
    final fitPoints = widget.routePoints.length > 1
        ? widget.routePoints
        : widget.markers.map((marker) => marker.point).toList();
    if (fitPoints.isEmpty) return;
    if (fitPoints.length == 1) {
      _controller.move(fitPoints.first, 16);
      return;
    }
    _controller.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(fitPoints),
      padding: const EdgeInsets.all(64),
      maxZoom: 16.5,
    ));
  }

  void _syncMapTheme() {
    if (mounted) setState(() => _nightMap = roadProNightMap.value);
  }

  Widget _buildFullScreenMapTiles(bool night) {
    final tiles = TileLayer(
      key: ValueKey('fullscreen-tiles-$night-${OfflineMaps.revision.value}'),
      urlTemplate: OfflineMaps.url,
      tileProvider: OfflineMaps.enabled ? FileTileProvider() : null,
      userAgentPackageName: 'com.roadpro.app',
      maxZoom: 19,
    );
    if (!night) return tiles;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        .34, 0, 0, 0, 0,
        0, .38, 0, 0, 0,
        0, 0, .52, 0, 10,
        0, 0, 0, 1, 0,
      ]),
      child: tiles,
    );
  }

  @override
  void dispose() {
    roadProNightMap.removeListener(_syncMapTheme);
    OfflineMaps.revision.removeListener(_syncMapTheme);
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
          onPressed: () => setRoadProMapThemeMode(_nightMap ? 'day' : 'night'),
          icon: Icon(_nightMap ? Icons.light_mode : Icons.dark_mode, color: yellow),
        ),
        IconButton(
          tooltip: 'Rotayı ekrana sığdır',
          onPressed: _fitContent,
          icon: const Icon(Icons.fit_screen, color: yellow),
        ),
      ],
    ),
    body: Stack(children: [
      FlutterMap(
        mapController: _controller,
        options: MapOptions(initialCenter: widget.center, initialZoom: 14, maxZoom: 19),
        children: [
          _buildFullScreenMapTiles(_nightMap),
          PolylineLayer(polylines: [
            Polyline(points: widget.routePoints, color: const Color(0xFF2196F3).withValues(alpha: .22), strokeWidth: 22),
            Polyline(points: widget.routePoints, color: const Color(0xFF164BA3).withValues(alpha: .48), strokeWidth: 14),
            Polyline(points: widget.routePoints, color: const Color(0xFF2585FF), strokeWidth: 5.5),
          ]),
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
  final String vehicleType;
  const _DriverMapMarker({required this.number, required this.name, required this.color, this.vehicleType = 'car'});
  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: const Color(0xEE111111), borderRadius: BorderRadius.circular(7), border: Border.all(color: color, width: 1.2)),
        child: Text('SÜRÜCÜ $number · $name', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900))),
      Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .20), border: Border.all(color: color, width: 2), boxShadow: [BoxShadow(color: color.withValues(alpha: .35), blurRadius: 10)]),
        alignment: Alignment.center, child: Icon(vehicleType == 'motorcycle' ? Icons.two_wheeler : Icons.directions_car_filled, color: color, size: 20)),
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
  final VoidCallback onOpenRadio;
  const FriendsScreen({super.key, required this.onOpenRadio});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Map<String, RoadProOnlineDriver>>(
    valueListenable: RoadProBus.onlineDrivers,
    builder: (context, peers, _) {
      final groupCode = RoadProBus.selectedGroupCode.value;
      final connected = RoadProBus.radioReady.value;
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
              const Text('Davet kodunu Ayarlar bölümünden görüntüleyebilir ve yönetebilirsin.', style: TextStyle(color: muted, fontSize: 10)),
            ]),
          ),
          const SizedBox(height: 18),
          Row(children: [
            const Expanded(child: Text('Konvoy üyeleri', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14))),
            Text('${drivers.length + (connected ? 1 : 0)} sürücü', style: const TextStyle(color: yellow, fontSize: 11)),
          ]),
          const SizedBox(height: 8),
          if (connected)
            _driverCard(context, RoadProBus.myName, '${RoadProBus.myName} · Bu cihaz', true, vehicleType: RoadProBus.vehicleType),
          ...peers.entries.map((entry) => _driverCard(
                context,
                entry.value.name,
                'Çevrimiçi · ${RoadProBus.peers.value[entry.key] == null ? 'Konum bekleniyor' : 'Konvoy üyesi'}',
                true,
                identity: entry.key, vehicleType: entry.value.vehicleType,
              )),
          if (drivers.isEmpty && !connected)
            const EmptyPanel(Icons.directions_car_filled, 'Henüz sürücü görünmüyor', 'Diğer sürücüler aynı grup koduyla bağlandığında burada listelenecek.'),
          const SizedBox(height: 10),
          const Text('Not: Bu test sürümünde davet kodu oda kodudur. Gerçek yönetici onayı ve tek kullanımlık davet için sunucu tarafı üyelik sistemi gerekir.', style: TextStyle(color: muted, fontSize: 11, height: 1.35)),
          const SizedBox(height: 18),
          GroupsScreen(onOpenRadio: onOpenRadio),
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
              if (!RoadProBus.onlineDrivers.value.containsKey(identity)) {
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sürücü artık çevrimiçi değil.')));
                return;
              }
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

  Widget _driverCard(BuildContext context, String name, String subtitle, bool online, {String? identity, String vehicleType = 'car'}) =>
      InkWell(
        onTap: identity == null ? null : () => _showDriverActions(context, identity, name),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF20202A), Color(0xFF121218)]),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: identity == null ? const Color(0xFFFFD400).withValues(alpha: .38) : const Color(0xFF42BFFF).withValues(alpha: .30)),
            boxShadow: [BoxShadow(color: (identity == null ? const Color(0xFFFFD400) : const Color(0xFF42BFFF)).withValues(alpha: .08), blurRadius: 12, spreadRadius: 1)],
          ),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: yellow.withValues(alpha: .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: yellow.withValues(alpha: .35)), boxShadow: [BoxShadow(color: yellow.withValues(alpha: .12), blurRadius: 10)]),
              child: Icon(vehicleType == 'motorcycle' ? Icons.two_wheeler : Icons.directions_car_filled, color: yellow, size: 21),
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
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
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
  bool _importingOffline = false;
  Future<void> _importOffline() async {
    if (_importingOffline) return;
    setState(() => _importingOffline = true);
    try {
      final count = await OfflineMaps.importPackage(RoadProBus.preferences!);
      if (mounted && count != null) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$count çevrimdışı harita karosu yüklendi.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Harita yüklenemedi: $e')));
    } finally {
      if (mounted) setState(() => _importingOffline = false);
    }
  }

  late final TextEditingController _serverController = TextEditingController(text: RoadProBus.secureServer);
  late final TextEditingController _channelController = TextEditingController(text: RoadProBus.selectedGroupCode.value);

  @override
  void dispose() {
    _channelController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Header('GÖRÜNÜM'),
      const SizedBox(height: 8),
      const Text('Gece görünümü otomatik olarak 19:00–07:00 arasında açılır. İstersen elle de seçebilirsin.', style: TextStyle(color: muted, fontSize: 11, height: 1.4)),
      const SizedBox(height: 8),
      ValueListenableBuilder<String>(
        valueListenable: roadProMapThemeMode,
        builder: (context, mode, _) => Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
            selected: mode == 'auto',
            avatar: const Icon(Icons.schedule, size: 17),
            label: const Text('OTOMATİK'),
            onSelected: (_) => setRoadProMapThemeMode('auto'),
            selectedColor: yellow,
            labelStyle: TextStyle(color: mode == 'auto' ? Colors.black : yellow, fontWeight: FontWeight.w700),
          ),
          ChoiceChip(
            selected: mode == 'night',
            avatar: const Icon(Icons.dark_mode, size: 17),
            label: const Text('GECE'),
            onSelected: (_) => setRoadProMapThemeMode('night'),
            selectedColor: yellow,
            labelStyle: TextStyle(color: mode == 'night' ? Colors.black : yellow, fontWeight: FontWeight.w700),
          ),
          ChoiceChip(
            selected: mode == 'day',
            avatar: const Icon(Icons.light_mode, size: 17),
            label: const Text('GÜNDÜZ'),
            onSelected: (_) => setRoadProMapThemeMode('day'),
            selectedColor: yellow,
            labelStyle: TextStyle(color: mode == 'day' ? Colors.black : yellow, fontWeight: FontWeight.w700),
          ),
        ]),
      ),
      const Divider(color: Colors.white12, height: 28),
      const Header('TELSİZ KANAL AYARLARI'),
      const SizedBox(height: 7),
      TextField(
        controller: _channelController,
        keyboardType: TextInputType.number,
        style: const TextStyle(color: Colors.white, letterSpacing: 2),
        decoration: const InputDecoration(
          labelText: 'Genel telsiz frekansı / kanal kodu',
          hintText: 'Örn. 58321',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.groups_outlined),
        ),
        onChanged: (value) {
          final code = value.trim();
          if (code.isNotEmpty) RoadProBus.selectedGroupCode.value = code;
        },
        onSubmitted: (value) async {
          final code = value.trim();
          if (code.isNotEmpty) {
            RoadProBus.selectedGroupCode.value = code;
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Telsiz kanal kodu bu oturum için seçildi.')));
          }
        },
      ),
      const SizedBox(height: 5),
      const Text('Kanal kodu yalnızca Ayarlar bölümünde görünür. Aynı kodu kullanan sürücüler aynı konvoy odasına bağlanır.', style: TextStyle(color: muted, fontSize: 11)),
      const Divider(color: Colors.white12, height: 28),
      const Header('GİZLİLİK VE GÜVENLİK'),
      TextField(controller: _serverController, keyboardType: TextInputType.url,
        decoration: const InputDecoration(labelText: 'Özel sunucu HTTPS adresi',
          hintText: 'https://roadpro.example.com', prefixIcon: Icon(Icons.dns))),
      const Text('Özel grup parolası ilk bağlantıda sorulur ve yalnızca oturum belleğinde kalır.', style: TextStyle(color: muted, fontSize: 11)),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () async {
          if (RoadProBus.room != null || RoadProBus.connectionStatus.value == 'BAĞLANIYOR' ||
              RoadProBus.connectionStatus.value == 'YENİDEN BAĞLANIYOR') {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Önce telsiz bağlantısını kapat.')));
            return;
          }
          try {
            final address = _serverController.text.trim().isEmpty ? '' : SecureConvoySession.validateBase(_serverController.text);
            RoadProBus.secureServer = address;
            await RoadProBus.preferences?.setString('roadpro_secure_server', address);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(address.isEmpty ? 'Eski test modu seçildi.' : 'Özel sunucu kaydedildi. Telsize yeniden bağlan.')));
            }
          } catch (e) {
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
          }
        }, icon: const Icon(Icons.save), label: const Text('GÜVENLİ SUNUCU AYARINI KAYDET')),
      const Text('Özel sunucu adresi boşsa eski test modu kullanılır. Sunucu ayarlıysa hata durumunda test moduna otomatik geçilmez.',
        style: TextStyle(color: muted, fontSize: 11)),

      Container(
        margin: const EdgeInsets.only(top: 8, bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(Icons.verified_user_outlined, color: yellow), SizedBox(width: 8), Text('GİZLİLİK KONTROLLERİ', style: TextStyle(fontWeight: FontWeight.w800))]),
          const SizedBox(height: 6),
          const Text('Uygulama ses, rota ve fotoğraf geçmişini kalıcı olarak saklamaz. Konum paylaşımını aşağıdan kapatabilirsin. Sistem izinlerini telefon ayarlarından yönetebilirsin.', style: TextStyle(color: muted, fontSize: 11, height: 1.35)),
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
        subtitle: const Text('Ses ve rota arşivi kapalı'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: const [Text('Uygulama telsiz sesini kaydetmez. Rota geçmişi saklanmaz; fotoğraflar yalnızca oturum belleğindedir. Hedef arama ve rota hesaplama için kullanılan harici servislerin kendi sunucu kayıt politikaları ROAD PRO tarafından kontrol edilemez.', style: TextStyle(color: muted, height: 1.4))],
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
        subtitle: const Text('Özel sunucuda grup parolasıyla giriş'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: const [Text('Test modunda grup kodu yeterlidir. Özel sunucu modunda grup parolası doğrulanır ve sunucu oda kapsamlı token üretir. Kişiye özel yönetici onayı ve uçtan uca şifreleme değildir.', style: TextStyle(color: muted, height: 1.4))],
      ),
      const SizedBox(height: 18),
      const Header('KONVOY VE ÇEVRİMDIŞI SÜRÜŞ'),
      ListTile(
        leading: const Icon(Icons.format_list_numbered, color: yellow),
        title: const Text('Konvoy sırası'),
        subtitle: const Text('1 = lider adayı · en son sıra = artçı'),
        trailing: DropdownButton<int>(value: RoadProBus.convoyOrder,
          items: [const DropdownMenuItem(value: 0, child: Text('Otomatik')),
            for (var i = 1; i <= 50; i++) DropdownMenuItem(value: i, child: Text('$i'))],
          onChanged: (value) async {
            if (value == null) return;
            setState(() => RoadProBus.convoyOrder = value);
            await RoadProBus.preferences?.setInt('roadpro_convoy_order', value);
          }),
      ),
      ListTile(leading: const Icon(Icons.social_distance, color: yellow),
        title: const Text('Konvoy mesafe uyarısı'),
        subtitle: const Text('En yakın araçla kuş uçuşu mesafe · 15 saniye'),
        trailing: DropdownButton<int>(value: RoadProBus.distanceLimit,
          items: [for (final n in [300, 500, 1000, 2000]) DropdownMenuItem(value: n, child: Text('$n m'))],
          onChanged: (value) async {
            if (value == null) return;
            setState(() => RoadProBus.distanceLimit = value);
            await RoadProBus.preferences?.setInt('roadpro_distance_limit', value);
          }),
      ),
      SwitchListTile(
        value: RoadProBus.backgroundLocation,
        secondary: const Icon(Icons.location_searching, color: yellow),
        title: const Text('Android arka plan konumu'),
        subtitle: const Text('Açık sürüş ve konvoy konumunda kalıcı sistem bildirimi · sonraki bağlantıda geçerli.'),
        onChanged: (value) async {
          setState(() => RoadProBus.backgroundLocation = value);
          await RoadProBus.preferences?.setBool('roadpro_background_location', value);
        },
      ),
      const ListTile(leading: Icon(Icons.no_photography_outlined, color: yellow),
        title: Text('Rota geçmişi kapalı'),
        subtitle: Text('Rotalar cihazda arşivlenmez.')),
      ListTile(leading: const Icon(Icons.map_outlined, color: yellow),
        title: Text(_importingOffline ? 'Harita yükleniyor…' : 'Çevrimdışı harita paketi yükle'),
        subtitle: const Text('İzinli OSM tabanlı XYZ PNG ZIP · z/x/y.png'),
        onTap: _importingOffline ? null : _importOffline),
      SwitchListTile(value: OfflineMaps.enabled,
        secondary: const Icon(Icons.signal_wifi_off, color: yellow),
        title: const Text('Çevrimdışı harita kullan'),
        subtitle: Text(OfflineMaps.directory == null ? 'Önce ZIP paketi yükle.' : 'Yalnızca yüklenen bölgeleri gösterir.'),
        onChanged: OfflineMaps.directory == null || _importingOffline ? null : (value) async {
          await OfflineMaps.setEnabled(value, RoadProBus.preferences!);
          if (mounted) setState(() {});
        }),
      const Divider(color: Colors.white12, height: 28),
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
        subtitle: Text('Sürüm 0.5.55 • Canlı sürücü listesi', style: TextStyle(color: muted)),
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
