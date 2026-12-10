import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/changelog.dart';

void main() {
  test('unseen changes span every skipped version, oldest first', () {
    expect(
      unseenChanges(lastSeen: '0.9.0', current: '1.0.0'),
      changelog['1.0.0'],
    );
    expect(unseenChanges(lastSeen: '1.0.0', current: '1.0.0'), isEmpty);
    expect(unseenChanges(lastSeen: '1.0.0', current: '0.9.0'), isEmpty);
  });
}
