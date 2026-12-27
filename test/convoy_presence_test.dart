import 'package:flutter_test/flutter_test.dart';
import 'package:road_pro/convoy_presence.dart';

void main() {
  test('departed member and old GPS disappear without needing local GPS', () {
    const previous = {
      'a': RoadProOnlineDriver('sidA', 'ALFA'),
      'b': RoadProOnlineDriver('sidB', 'BRAVO'),
    };
    const membership = {'b': RoadProOnlineDriver('sidB', 'Unknown')};
    final online = reconcileOnlineDrivers(previous, membership);
    expect(online.keys, ['b']);
    expect(online['b']!.name, 'BRAVO');
    expect(retainOnlineLocations({'a': 1, 'b': 2}, previous, online), {'b': 2});
  });

  test('rejoined identity replaces old connection and cannot inherit GPS', () {
    const previous = {'a': RoadProOnlineDriver('old', 'ALFA')};
    const membership = {'a': RoadProOnlineDriver('new', 'New member')};
    final online = reconcileOnlineDrivers(previous, membership);
    expect(online.length, 1);
    expect(online['a']!.connectionId, 'new');
    expect(online['a']!.name, 'New member');
    expect(retainOnlineLocations({'a': 1}, previous, online), isEmpty);
  });

  test('online member without GPS is included while an offline one is excluded', () {
    final online = reconcileOnlineDrivers(
      const {'old': RoadProOnlineDriver('sidOld', 'Old')},
      const {'new': RoadProOnlineDriver('sidNew', 'New')},
    );
    expect(online.keys, ['new']);
    expect(retainOnlineLocations({'old': 1}, const {}, online), isEmpty);
  });

  test('disconnect from room clears previous roster and positions', () {
    const previous = {'a': RoadProOnlineDriver('sidA', 'ALFA')};
    final online = reconcileOnlineDrivers(previous, const {});
    expect(online, isEmpty);
    expect(retainOnlineLocations({'a': 1}, previous, online), isEmpty);
  });
}
