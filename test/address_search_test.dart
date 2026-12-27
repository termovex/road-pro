import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:road_pro/address_search.dart';

Map<String, dynamic> fixture(String name, String type, String lat,
    {String? number}) => {
  'display_name': name, 'addresstype': type,
  'lat': lat, 'lon': '29.1',
  'address': {if (number != null) 'house_number': number},
};

void main() {
  test('Türkçe adres kısaltmaları ve daire numarası düzenlenir', () {
    const raw = 'Soğanlık Mah. Atatürk Cd. No: 12 Daire 4, Kartal İstanbul';
    final value = RoadProAddressSearch.normalize(raw);
    expect(value, contains('Soğanlık Mahallesi'));
    expect(value, contains('Atatürk Caddesi 12'));
    expect(value, isNot(contains('Daire')));
    expect(RoadProAddressSearch.fallbackQuery(raw), isNot(contains('12')));
    expect(RoadProAddressSearch.isStreetQuery(raw), isTrue);
  });

  test('il merkezi yerine sokak sonuçlarını da listeler, ilk sonucu seçmez', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(jsonEncode([
        fixture('İstanbul, Türkiye', 'city', '41.0'),
        fixture('Atatürk Caddesi, Kartal, İstanbul', 'road', '40.9'),
        fixture('12 Atatürk Caddesi, Kartal, İstanbul', 'house', '40.91', number: '12'),
        {'lat': 'bad', 'lon': '1', 'display_name': 'Geçersiz'},
      ]), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final search = RoadProAddressSearch(client: client, minimumInterval: Duration.zero);
    addTearDown(search.close);
    final found = await search.search('Atatürk Cd. Kartal İstanbul');
    expect(found.length, 3);
    expect(found[0].kind, 'Cadde / Sokak');
    expect(found[1].kind, 'Kapı No: 12');
    expect(found[2].streetOrBuilding, isFalse);
    expect(requests.single.queryParameters['limit'], '8');
    expect(requests.single.queryParameters['addressdetails'], '1');
    await search.search('Atatürk Cd. Kartal İstanbul');
    expect(requests.length, 1);
  });

  test('ilk istek sadece şehir döndürürse sadeleştirilmiş adresi dener', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      final results = calls == 1
        ? [fixture('İstanbul', 'city', '41.0')]
        : [fixture('Örnek Sokak, Kartal, İstanbul', 'road', '40.95')];
      return http.Response(jsonEncode(results), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final search = RoadProAddressSearch(client: client, minimumInterval: Duration.zero);
    addTearDown(search.close);
    final found = await search.search('Örnek Sk. No: 9 Kartal İstanbul');
    expect(calls, 2);
    expect(found.first.kind, 'Cadde / Sokak');
    expect(found.length, 2);
  });
}
