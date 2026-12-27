import 'package:flutter_test/flutter_test.dart';
import 'package:road_pro/main.dart';

void main() {
  setUp(() => RoadProBus.clear());
  tearDown(() => RoadProBus.clear());

  test('Yeni lider hedefi bir kez bildirilir, tekrar paketleri bildirim üretmez', () {
    var notifications = 0;
    void count() { notifications++; }
    RoadProBus.incomingRouteTarget.addListener(count);
    addTearDown(() => RoadProBus.incomingRouteTarget.removeListener(count));
    const first = RoadProRouteTarget('Birinci hedef', 40, 29);
    RoadProBus.receiveTarget(first);
    expect(RoadProBus.routeTarget.value, same(first));
    expect(RoadProBus.incomingRouteTarget.value, same(first));
    RoadProBus.receiveTarget(const RoadProRouteTarget('Birinci hedef', 40, 29));
    expect(notifications, 1);
    const next = RoadProRouteTarget('İkinci hedef', 41, 29);
    RoadProBus.receiveTarget(next);
    expect(notifications, 2);
    expect(RoadProBus.routeTarget.value, same(next));
    expect(RoadProBus.incomingRouteTarget.value, same(next));
  });

  test('Yerel hedef seçimi kendiliğinden lider bildirimi üretmez', () {
    RoadProBus.routeTarget.value = const RoadProRouteTarget('Yerel hedef', 40, 29);
    expect(RoadProBus.incomingRouteTarget.value, isNull);
  });

  test('Bağlantı sıfırlanınca hedef ve bildirim temizlenir', () {
    RoadProBus.receiveTarget(const RoadProRouteTarget('Eski hedef', 40, 29));
    RoadProBus.clear();
    expect(RoadProBus.routeTarget.value, isNull);
    expect(RoadProBus.incomingRouteTarget.value, isNull);
    expect(RoadProBus.sharedTarget, isNull);
  });
}
