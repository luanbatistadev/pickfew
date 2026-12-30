import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pickfew/services/delete_quota.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('counts deletes within the day and resets the next day', () async {
    var now = DateTime(2026, 12, 29, 23, 50);
    final quota = DeleteQuota(clock: () => now);

    expect(await quota.remaining(), freeDeletesPerDay);
    await quota.record(4);
    await quota.record(0);
    expect(await quota.remaining(), freeDeletesPerDay - 4);
    await quota.record(20);
    expect(await quota.remaining(), 0);

    now = DateTime(2026, 12, 30, 0, 5);
    expect(await quota.remaining(), freeDeletesPerDay);
    await quota.record(3);
    expect(await quota.remaining(), freeDeletesPerDay - 3);
  });
}
