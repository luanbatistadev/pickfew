import '../models/media_item.dart';

const _daysInWeek = 7;
const _daysInMonth = 30;
const _daysIn3Months = 90;
const _daysIn6Months = 180;

const _screenshotTitlePatterns = [
  'screenshot',
  'captura',
  'screen_',
  'screen-',
];

enum ScreenshotAge {
  lastWeek,
  lastMonth,
  last3Months,
  last6Months,
  olderThan6Months,
}

class ScreenshotGroup {
  final ScreenshotAge age;
  final List<MediaItem> items;

  const ScreenshotGroup({required this.age, required this.items});
}

ScreenshotAge screenshotAgeOf(DateTime date, DateTime now) {
  final diff = now.difference(date).inDays;
  if (diff <= _daysInWeek) return ScreenshotAge.lastWeek;
  if (diff <= _daysInMonth) return ScreenshotAge.lastMonth;
  if (diff <= _daysIn3Months) return ScreenshotAge.last3Months;
  if (diff <= _daysIn6Months) return ScreenshotAge.last6Months;
  return ScreenshotAge.olderThan6Months;
}

bool looksLikeScreenshot(String? title) {
  if (title == null) return false;
  final lower = title.toLowerCase();
  return _screenshotTitlePatterns.any((pattern) => lower.contains(pattern));
}
