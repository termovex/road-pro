import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';
import 'package:url_launcher/url_launcher.dart';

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
  final TextEditingController _destination = TextEditingController();

  Future<void> _openNavigation() async {
    final destination = _destination.text.trim();
    if (destination.isEmpty) {
      info(context, 'Navigasyon', 'Önce gidilecek adresi veya yeri yaz.');
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
      'travelmode': 'driving',
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) info(context, 'Navigasyon açılamadı', 'Google Haritalar bağlantısı açılamadı.');
    }
  }

  @override
  void dispose() {
    _destination.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Header('NAVİGASYON'),
          const SizedBox(height: 12),
          const Text('Bir adres veya yer adı girerek Google Haritalar üzerinden yol tarifi başlatabilirsin.',
            style: TextStyle(color: muted, height: 1.5)),
          const SizedBox(height: 14),
          TextField(
            controller: _destination,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Gidilecek yer',
              hintText: 'Örn. Kadıköy, İstanbul',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.location_on_outlined),
            ),
            onSubmitted: (_) => _openNavigation(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _openNavigation,
              style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: Colors.black, padding: const EdgeInsets.all(15)),
              icon: const Icon(Icons.navigation),
              label: const Text('NAVİGASYONU BAŞLAT', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(height: 22),
          const Header('CANLI KONUM PAYLAŞIMI'),
          const SizedBox(height: 10),
          const InfoTile(Icons.map_outlined, 'Grup haritası', 'Arkadaşların canlı GPS konumları henüz bir konum sunucusuna bağlanmadı.', 'Sonraki aşama'),
          const InfoTile(Icons.location_on_outlined, 'Konum paylaşımı', 'İzin ve grup üyeliği altyapısı eklendiğinde etkinleştirilecek.', 'Kapalı'),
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
              'Sürüm 0.2.0 • Ses bağlantısı test paketi',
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
