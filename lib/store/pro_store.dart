import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../services/category_scanner.dart';

const revenueCatIosKey = String.fromEnvironment('REVENUECAT_IOS_KEY');
const revenueCatAndroidKey = String.fromEnvironment('REVENUECAT_ANDROID_KEY');
const proEntitlementId = 'pro';

enum PurchaseOutcome { purchased, cancelled, failed, unavailable }

class ProStore {
  static final ProStore _instance = ProStore._internal();
  factory ProStore() => _instance;
  ProStore._internal();

  final isPro = ValueNotifier(false);
  CategoryScanner? scanner;
  var _configured = false;

  bool get isAvailable => _configured;

  Future<void> configure({String? apiKey}) async {
    apiKey ??= Platform.isAndroid ? revenueCatAndroidKey : revenueCatIosKey;
    if (apiKey.isEmpty || _configured) return;
    await Purchases.configure(PurchasesConfiguration(apiKey));
    _configured = true;
    Purchases.addCustomerInfoUpdateListener(_apply);
    _apply(await Purchases.getCustomerInfo());
  }

  void _apply(CustomerInfo info) =>
      isPro.value = info.entitlements.active.containsKey(proEntitlementId);

  Future<Offering?> offering() async {
    if (!_configured) return null;
    try {
      return (await Purchases.getOfferings()).current;
    } catch (e) {
      debugPrint('Offerings failed: $e');
      return null;
    }
  }

  Future<PurchaseOutcome> purchase(Package package) async {
    if (!_configured) return PurchaseOutcome.unavailable;
    try {
      final result = await Purchases.purchase(PurchaseParams.package(package));
      _apply(result.customerInfo);
      return isPro.value ? PurchaseOutcome.purchased : PurchaseOutcome.failed;
    } on PlatformException catch (e) {
      return PurchasesErrorHelper.getErrorCode(e) ==
              PurchasesErrorCode.purchaseCancelledError
          ? PurchaseOutcome.cancelled
          : PurchaseOutcome.failed;
    }
  }

  Future<bool> restore() async {
    if (!_configured) return false;
    try {
      _apply(await Purchases.restorePurchases());
    } catch (e) {
      debugPrint('Restore failed: $e');
    }
    return isPro.value;
  }
}
