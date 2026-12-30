import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

typedef AnalyticsSink =
    Future<void> Function(String name, Map<String, Object> params);

Future<void> _firebaseSink(String name, Map<String, Object> params) =>
    FirebaseAnalytics.instance.logEvent(name: name, parameters: params);

enum PaywallSource { home, limit }

enum PaywallPlanName { annual, weekly }

enum PurchaseFailure { cancelled, error }

enum DeleteCategory {
  duplicates('duplicates'),
  blurry('blurry'),
  prints('prints'),
  largeVideos('large_videos'),
  onThisDay('on_this_day'),
  review('review');

  const DeleteCategory(this.value);

  final String value;
}

class Analytics {
  static AnalyticsSink sink = _firebaseSink;

  static void _log(String name, [Map<String, Object> params = const {}]) {
    try {
      sink(name, params).catchError((Object e) {
        debugPrint('Analytics $name failed: $e');
      });
    } catch (e) {
      debugPrint('Analytics $name failed: $e');
    }
  }

  static void paywallView(PaywallSource source) =>
      _log('paywall_view', {'source': source.name});

  static void paywallClose(PaywallSource source) =>
      _log('paywall_close', {'source': source.name});

  static void purchaseStart(PaywallPlanName plan) =>
      _log('purchase_start', {'plan': plan.name});

  static void purchaseDone(PaywallPlanName plan) =>
      _log('purchase_done', {'plan': plan.name});

  static void purchaseFail(PaywallPlanName plan, PurchaseFailure reason) =>
      _log('purchase_fail', {'plan': plan.name, 'reason': reason.name});

  static void restoreDone({required bool pro}) =>
      _log('restore_done', {'pro': pro.toString()});

  static void limitHit({required int selected, required int left}) =>
      _log('limit_hit', {'selected': selected, 'left': left});

  static void deleteDone({
    required DeleteCategory category,
    required int count,
    required int bytes,
  }) => _log('delete_done', {
    'category': category.value,
    'count': count,
    'bytes': bytes,
  });

  static void scanDone({required int assets, required int ms}) =>
      _log('scan_done', {'assets_bucket': _bucket(assets), 'ms': ms});

  static String _bucket(int assets) {
    for (final (limit, label) in _buckets) {
      if (assets < limit) return label;
    }
    return '50k+';
  }
}

const _buckets = [(1000, '<1k'), (10000, '1k-10k'), (50000, '10k-50k')];
