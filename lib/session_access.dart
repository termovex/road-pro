/// In-memory permission to reconnect to the same channel in this app session.
/// A privacy reset invalidates both credentials and outstanding connection work.
class RoadProSessionAccess {
  String? _channel;
  String? _server;
  String? _phrase;
  int _generation = 0;

  int get generation => _generation;
  String get phrase => _phrase ?? '';
  static String normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '');

  bool allows(String channel, String server) =>
      _channel != null && _channel == normalize(channel) && _server == server;

  void authorize(String channel, String server, String phrase) {
    final normalized = normalize(channel);
    if (normalized.isEmpty || (server.isNotEmpty && phrase.length < 12)) {
      throw ArgumentError('Geçerli kanal kodu ve grup parolası gerekli.');
    }
    _channel = normalized;
    _server = server;
    _phrase = phrase;
  }

  bool isCurrent(int generation) => generation == _generation;

  void reset() {
    _generation++;
    _channel = null;
    _server = null;
    _phrase = null;
  }
}
