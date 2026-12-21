import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/house_activity.dart';

void main() {
  test('Every supported event describes its recorded action', () {
    final date = DateTime.utc(2026, 12, 21, 8, 30);
    for (final type in HouseActivityType.values) {
      final result = HouseActivity.tryFromData({
        'actorUid': 'aurora',
        'actorName': 'Aurora',
        'type': type.name,
        'detail': 'Example',
      }, date);
      expect(result?.type, type);
      expect(result?.createdAt, date);
      expect(result?.title, 'Aurora ${type.description}');
    }
  });

  test('Legacy or invalid events are ignored, never invented', () {
    expect(HouseActivity.tryFromData({}, null), isNull);
    expect(
      HouseActivity.tryFromData({
        'actorUid': 'aurora',
        'actorName': 'Aurora',
        'type': 'unknown',
        'detail': '',
      }, DateTime.utc(2026, 12, 21)),
      isNull,
    );
  });

  test('Pending server timestamps do not create fake activity dates', () {
    expect(
      HouseActivity.tryFromData({
        'actorUid': 'aurora',
        'actorName': 'Aurora',
        'type': 'absenceAdded',
        'detail': '2026-12-21',
      }, null),
      isNull,
    );
  });
}
