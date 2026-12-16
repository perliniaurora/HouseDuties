import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/utils/group_invite_code.dart';

void main() {
  test('Encodes and decodes a group invite', () {
    const groupId = 'testGroup123';

    final code = GroupInviteCode.encode(groupId);

    expect(GroupInviteCode.decode(code), groupId);
  });

  test('Rejects unrelated QR codes', () {
    expect(GroupInviteCode.decode('https://google.com'), isNull);
  });

  test('Rejects invalid group IDs', () {
    expect(GroupInviteCode.decode('houseduties:group:'), isNull);
    expect(GroupInviteCode.decode('houseduties:group:a/b'), isNull);
    expect(GroupInviteCode.decode(null), isNull);
  });
}
