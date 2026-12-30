import 'package:shared_preferences/shared_preferences.dart';

const freeDeletesPerDay = 15;
const _dayKey = 'deleteQuotaDay';
const _countKey = 'deleteQuotaCount';

String _day(DateTime now) => '${now.year}-${now.month}-${now.day}';

class DeleteQuota {
  const DeleteQuota({this.clock = DateTime.now});

  final DateTime Function() clock;

  int _usedToday(SharedPreferences prefs) =>
      prefs.getString(_dayKey) == _day(clock())
      ? prefs.getInt(_countKey) ?? 0
      : 0;

  Future<int> remaining() async {
    final prefs = await SharedPreferences.getInstance();
    final left = freeDeletesPerDay - _usedToday(prefs);
    return left < 0 ? 0 : left;
  }

  Future<void> record(int deleted) async {
    if (deleted <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    final used = _usedToday(prefs);
    await prefs.setString(_dayKey, _day(clock()));
    await prefs.setInt(_countKey, used + deleted);
  }
}
