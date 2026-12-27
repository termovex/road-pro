import 'package:flutter_test/flutter_test.dart';
import 'package:road_pro/session_access.dart';

void main() {
  test('one entered code permits same-session reconnection until reset', () {
    final access = RoadProSessionAccess();
    expect(access.allows('58321', ''), isFalse);
    final token = access.generation;
    access.authorize('58321', '', '');
    expect(access.allows('58321', ''), isTrue);
    expect(access.allows('58321', ''), isTrue);
    expect(access.allows('58322', ''), isFalse);
    expect(access.isCurrent(token), isTrue);
    access.reset();
    expect(access.allows('58321', ''), isFalse);
    expect(access.isCurrent(token), isFalse);
    expect(access.phrase, isEmpty);
  });

  test('private server phrase is scoped to channel and server, then erased', () {
    final access = RoadProSessionAccess();
    expect(() => access.authorize('group', 'https://example.com', 'short'),
        throwsArgumentError);
    access.authorize('group', 'https://example.com', 'long-passphrase');
    expect(access.allows('group', 'https://example.com'), isTrue);
    expect(access.allows('group', ''), isFalse);
    expect(access.phrase, 'long-passphrase');
    access.reset();
    expect(access.phrase, isEmpty);
    expect(access.allows('group', 'https://example.com'), isFalse);
  });
}
