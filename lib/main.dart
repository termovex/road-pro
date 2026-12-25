import 'package:flutter/material.dart';

void main() => runApp(const DostTelsizApp());

const yellow = Color(0xFFFFD400);
const bg = Color(0xFF090909);
const panel = Color(0xFF171717);
const muted = Color(0xFF9B9B9B);

class DostTelsizApp extends StatelessWidget {
  const DostTelsizApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'DOST TELSİZ',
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
    'DOST TELSİZ',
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
                'DT',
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
  bool pressed = false;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Header('TELSİZ KANALI'),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aile Grubu',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '0 kişi bağlı • Sunucu bağlantısı bekleniyor',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(Icons.expand_more, color: yellow),
            ]),
          ),
          const SizedBox(height: 30),
          Center(
            child: Column(children: [
              Text(
                pressed ? 'KONUŞMA MODU' : 'BASILI TUT VE KONUŞ',
                style: TextStyle(
                  color: pressed ? yellow : Colors.white,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 22),
              GestureDetector(
                onTapDown: (_) => setState(() => pressed = true),
                onTapUp: (_) => setState(() => pressed = false),
                onTapCancel: () => setState(() => pressed = false),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 205,
                  height: 205,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: yellow,
                    border: Border.all(color: Colors.white24, width: 5),
                    boxShadow: [
                      BoxShadow(
                        color: yellow.withValues(alpha: .22),
                        blurRadius: 28,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.mic, color: Colors.black, size: 58),
                      const SizedBox(height: 8),
                      Text(
                        pressed ? 'KONUŞUYORSUN' : 'BAS-KONUŞ',
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Konuşmak için düğmeye basılı tut',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ]),
          ),
          const SizedBox(height: 30),
          const Header('KANAL DURUMU'),
          const SizedBox(height: 10),
          const InfoTile(
            Icons.lock_outline,
            'Uçtan uca şifreleme',
            'Güvenli ses altyapısı sonraki aşamada bağlanacak',
            'Hazırlanıyor',
          ),
          const InfoTile(
            Icons.wifi_tethering,
            'Ses bağlantısı',
            'Henüz ses sunucusuna bağlı değil',
            'Çevrimdışı',
          ),
          const SizedBox(height: 10),
          const Text(
            'Not: Bas-konuş düğmesi şu anda arayüz prototipidir; henüz ses göndermez.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 11),
          ),
        ],
      );
}

class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Header('ARKADAŞLARININ KONUMU'),
            const SizedBox(height: 14),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white10),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.map_outlined, color: yellow, size: 65),
                    SizedBox(height: 14),
                    Text(
                      'CANLI HARİTA',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.3,
                      ),
                    ),
                    SizedBox(height: 8),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 25),
                      child: Text(
                        'Harita sağlayıcısı ve canlı konum paylaşımı sonraki geliştirme adımında eklenecek.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const InfoTile(
              Icons.location_on_outlined,
              'Konum paylaşımı',
              'Şu anda kapalı',
              'Kapalı',
            ),
          ],
        ),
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
            title: Text('DOST TELSİZ'),
            subtitle: Text(
              'Sürüm 0.1.0 • İlk geliştirme paketi',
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
