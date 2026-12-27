import 'dart:convert';
import 'package:http/http.dart' as http;

/// Credentials stay in memory, not in SharedPreferences or the source.
class SecureConvoySession {
  final String base;
  final String session;
  SecureConvoySession(this.base, this.session);

  static String validateBase(String value) {
    final clean = value.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(clean);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty ||
        uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) {
      throw Exception('Güvenli sunucu adresi HTTPS olmalı.');
    }
    return clean;
  }

  static Future<Map<String, dynamic>> connect(String address, String phrase,
      String room, String name) async {
    final base = validateBase(address);
    final response = await http.post(Uri.parse('$base/connection-details'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'room_name': room, 'participant_name': name, 'passphrase': phrase}),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw Exception('Güvenli grup bağlantısı reddedildi veya sunucu ulaşılamıyor.');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['session'] is! String || data['participantIdentity'] is! String ||
        data['participantToken'] is! String || data['serverUrl'] is! String) {
      throw Exception('Güvenli sunucu eksik bağlantı bilgisi döndürdü.');
    }
    return data;
  }

  Future<Map<String, dynamic>> _floor(String action) async {
    final response = await http.post(Uri.parse('$base/floor/$action'),
      headers: {'Authorization': 'Bearer $session', 'Content-Type': 'application/json'},
      body: '{}').timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw Exception('Konuşma sırası sunucusuna ulaşılamadı.');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<bool> acquire() async => (await _floor('acquire'))['granted'] == true;
  Future<void> release() async { await _floor('release'); }
}
