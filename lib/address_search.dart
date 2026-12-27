import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

class RoadProAddressResult {
  final String address;
  final double latitude;
  final double longitude;
  final String kind;
  final bool streetOrBuilding;

  const RoadProAddressResult({
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.kind,
    required this.streetOrBuilding,
  });

  static RoadProAddressResult? fromJson(Map<String, dynamic> json) {
    final lat = double.tryParse(json['lat'].toString());
    final lon = double.tryParse(json['lon'].toString());
    final label = json['display_name']?.toString().trim() ?? '';
    if (lat == null || lon == null || !lat.isFinite || !lon.isFinite ||
        lat.abs() > 90 || lon.abs() > 180 || label.isEmpty) {
      return null;
    }
    final rawAddress = json['address'];
    final address = rawAddress is Map ? rawAddress : const <String, dynamic>{};
    final type = (json['addresstype'] ?? json['type'] ?? '').toString();
    final category = (json['category'] ?? json['class'] ?? '').toString();
    final houseNumber = address['house_number']?.toString() ?? '';
    final isBuilding = houseNumber.isNotEmpty || type == 'house' ||
        type == 'building' || category == 'building';
    final isStreet = type == 'road' || type == 'street' ||
        category == 'highway';
    final String kind;
    if (isBuilding) {
      kind = houseNumber.isNotEmpty ? 'Kapı No: $houseNumber' : 'Bina';
    } else if (isStreet) {
      kind = 'Cadde / Sokak';
    } else if (['neighbourhood', 'suburb', 'quarter', 'village', 'hamlet']
        .contains(type)) {
      kind = 'Mahalle / Köy';
    } else if (['city_district', 'district', 'county', 'municipality']
        .contains(type)) {
      kind = 'İlçe / Bölge';
    } else if (['city', 'town', 'state', 'province', 'administrative', 'country']
        .contains(type) || category == 'boundary') {
      kind = 'İl / Yerleşim';
    } else {
      kind = 'Yer / İşletme';
    }
    return RoadProAddressResult(
      address: label,
      latitude: lat,
      longitude: lon,
      kind: kind,
      streetOrBuilding: isBuilding || isStreet,
    );
  }
}

// The geocoder receives a broad search box, not the precise GPS fix.
class RoadProSearchArea {
  final double latitude;
  final double longitude;
  static const radiusKm = 20.0;

  RoadProSearchArea.around(double lat, double lon)
      : latitude = (lat * 100).round() / 100,
        longitude = (lon * 100).round() / 100;

  String get viewbox {
    const dLat = radiusKm / 110.0;
    final dLon = radiusKm /
        (110.0 * math.max(0.01, math.cos(latitude * math.pi / 180)));
    final west = math.max(-180.0, longitude - dLon);
    final east = math.min(180.0, longitude + dLon);
    final north = math.min(90.0, latitude + dLat);
    final south = math.max(-90.0, latitude - dLat);
    return [west, north, east, south]
        .map((v) => v.toStringAsFixed(4)).join(',');
  }

  double distanceKm(RoadProAddressResult result) {
    const rad = math.pi / 180;
    final a = math.sin((result.latitude - latitude) * rad / 2);
    final b = math.sin((result.longitude - longitude) * rad / 2);
    final h = a * a + math.cos(latitude * rad) *
        math.cos(result.latitude * rad) * b * b;
    return 12742.0 * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  bool contains(RoadProAddressResult result) =>
      distanceKm(result) <= radiusKm;
}

class RoadProAddressSearch {
  final http.Client _client;
  final Duration minimumInterval;
  final Map<String, List<RoadProAddressResult>> _cache = {};
  int _cacheGeneration = 0;
  void clearCache() {
    _cacheGeneration++;
    _cache.clear();
  }
  Future<void> _queue = Future<void>.value();
  DateTime? _lastRequest;

  RoadProAddressSearch({http.Client? client,
    this.minimumInterval = const Duration(milliseconds: 1100)})
      : _client = client ?? http.Client();

  static String normalize(String input, {bool removeNumber = false}) {
    var value = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    const abbreviations = <String, String>{
      'mah|mh': 'Mahallesi',
      'cad|cd': 'Caddesi',
      'sok|sk': 'Sokak',
      'bul|bulv|blv': 'Bulvarı',
    };
    for (final entry in abbreviations.entries) {
      value = value.replaceAllMapped(
        RegExp('(^|[\\s,])(?:${entry.key})\\.?(?=[\\s,]|\$)',
            caseSensitive: false),
        (m) => '${m[1]}${entry.value}',
      );
    }
    // Kat ve daire numarası harita üzerindeki bina adresi değildir.
    value = value.replaceAll(
      RegExp(r'(^|[\s,])(?:daire|dairesi|kat|d)\s*[:.]?\s*\d+[a-z]?(?=\s|,|$)',
        caseSensitive: false), ' ');
    final number = RegExp(r'(^|[\s,])(?:no|numara)\s*[:.]?\s*(\d+[a-z]?(?:/\d+)?)(?=\s|,|$)',
      caseSensitive: false);
    value = value.replaceAllMapped(number, (m) => removeNumber ? ' ' : '${m[1]}${m[2]}');
    return value.replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'\s*,\s*'), ', ')
        .replaceAll(RegExp(r'(,\s*){2,}'), ', ')
        .replaceAll(RegExp(r'^[,\s]+|[,\s]+$'), '').trim();
  }

  static bool isStreetQuery(String input) => RegExp(
    r'(^|[\s,])(?:cadde(?:si)?|sokak|sokağı|bulvarı|bulvar|cad\.?|cd\.?|sok\.?|sk\.?|bulv\.?)(?=\s|,|$)',
    caseSensitive: false,
  ).hasMatch(normalize(input));

  static String fallbackQuery(String input) {
    final simplified = normalize(input, removeNumber: true);
    // Virgül, Nominatim'in adres parçası eşleştirmesini kolaylaştırır.
    return simplified.replaceAllMapped(
      RegExp(r'(Mahallesi|Caddesi|Sokak|Sokağı|Bulvarı)\s+(?!,)',
        caseSensitive: false),
      (m) => '${m[1]}, ',
    );
  }

  Future<List<RoadProAddressResult>> search(String input, {RoadProSearchArea? area, bool turkeyOnly = false}) async {
    final generation = _cacheGeneration;
    final primary = normalize(input);
    if (primary.isEmpty) {
      return const [];
    }
    final first = await _request(primary, area, turkeyOnly);
    if (generation != _cacheGeneration) return const [];
    final fallback = fallbackQuery(input);
    final needsDetail = isStreetQuery(input) &&
        !first.any((result) => result.streetOrBuilding);
    if ((first.isEmpty || needsDetail) &&
        fallback.isNotEmpty && fallback != primary) {
      final second = await _request(fallback, area, turkeyOnly);
      if (generation != _cacheGeneration) return const [];
      return _rank([...second, ...first], area);
    }
    return _rank(first, area);
  }

  static List<RoadProAddressResult> _rank(
      List<RoadProAddressResult> rows, RoadProSearchArea? area) {
    final detailed = rows.where((r) => r.streetOrBuilding).toList();
    final broad = rows.where((r) => !r.streetOrBuilding).toList();
    if (area != null) {
      int compare(RoadProAddressResult a, RoadProAddressResult b) =>
          area.distanceKm(a).compareTo(area.distanceKm(b));
      detailed.sort(compare);
      broad.sort(compare);
    }
    return _unique([...detailed, ...broad]);
  }

  Future<List<RoadProAddressResult>> _request(
      String query, RoadProSearchArea? area, bool turkeyOnly) {
    final generation = _cacheGeneration;
    final pending = _queue.then((_) => generation == _cacheGeneration
        ? _performRequest(query, area, turkeyOnly)
        : Future<List<RoadProAddressResult>>.value(const []));
    _queue = pending.then<void>((_) {}, onError: (Object error, StackTrace stackTrace) {});
    return pending;
  }

  Future<List<RoadProAddressResult>> _performRequest(
      String query, RoadProSearchArea? area, bool turkeyOnly) async {
    final generation = _cacheGeneration;
    final key = '${area?.viewbox ?? 'world'}|$turkeyOnly|${query.toLowerCase()}';
    final cached = _cache[key];
    if (cached != null) {
      return cached;
    }
    final last = _lastRequest;
    if (last != null) {
      final wait = minimumInterval - DateTime.now().difference(last);
      if (wait > Duration.zero) {
        await Future<void>.delayed(wait);
      }
    }
    if (generation != _cacheGeneration) return const [];
    _lastRequest = DateTime.now();
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': query,
      'format': 'jsonv2',
      'addressdetails': '1',
      'accept-language': 'tr,en',
      'limit': '8',
      if (area != null) 'viewbox': area.viewbox,
      if (area != null) 'bounded': '1',
      if (turkeyOnly) 'countrycodes': 'tr',
    });
    final response = await _client.get(uri, headers: {
      'User-Agent': 'ROAD-PRO/0.5.55 (navigation)',
      'Accept': 'application/json',
    }).timeout(const Duration(seconds: 20));
    if (response.statusCode == 429) {
      throw Exception('Adres arama servisi yoğun. Biraz sonra tekrar deneyin.');
    }
    if (response.statusCode != 200) {
      throw Exception('Adres arama servisi yanıt vermedi.');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! List) {
      throw const FormatException('Geçersiz adres yanıtı.');
    }
    final parsed = <RoadProAddressResult>[];
    for (final row in body) {
      if (row is Map<String, dynamic>) {
        final result = RoadProAddressResult.fromJson(row);
        if (result != null && (area == null || area.contains(result))) {
          parsed.add(result);
        }
      }
    }
    final results = List<RoadProAddressResult>.unmodifiable(_unique(parsed));
    if (_cache.length >= 48) {
      _cache.remove(_cache.keys.first);
    }
    if (generation == _cacheGeneration) _cache[key] = results;
    return results;
  }

  static List<RoadProAddressResult> _unique(List<RoadProAddressResult> rows) {
    final seen = <String>{};
    return rows.where((r) => seen.add(
      '${r.latitude.toStringAsFixed(6)},${r.longitude.toStringAsFixed(6)}',
    )).take(8).toList();
  }

  void close() => _client.close();
}
