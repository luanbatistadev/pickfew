import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/analytics.dart';
import '../services/category_scanner.dart';
import '../services/category_summary.dart';
import '../store/pro_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text_styles.dart';

const termsUrl = 'https://pickfew.app/terms';
const privacyUrl = 'https://pickfew.app/privacy';
const _fallbackCurrency = 'BRL';
const _fallbackAnnualPrice = 99.90;
const _fallbackWeeklyPrice = 14.90;

typedef PaywallPlan = ({Package? package, double price, String currency});

Future<bool> showPaywall(
  BuildContext context, {
  required PaywallSource source,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          PaywallScreen(source: source, scanner: ProStore().scanner),
    ),
  );
  return ProStore().isPro.value;
}

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, required this.source, this.scanner});

  final PaywallSource source;
  final CategoryScanner? scanner;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  final _annual = ValueNotifier<PaywallPlan>((
    package: null,
    price: _fallbackAnnualPrice,
    currency: _fallbackCurrency,
  ));
  final _weekly = ValueNotifier<PaywallPlan>((
    package: null,
    price: _fallbackWeeklyPrice,
    currency: _fallbackCurrency,
  ));
  final _annualSelected = ValueNotifier(true);
  final _busy = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    Analytics.paywallView(widget.source);
    _loadOffering();
  }

  @override
  void dispose() {
    Analytics.paywallClose(widget.source);
    _annual.dispose();
    _weekly.dispose();
    _annualSelected.dispose();
    _busy.dispose();
    super.dispose();
  }

  Future<void> _loadOffering() async {
    final offering = await ProStore().offering();
    if (!mounted || offering == null) return;
    PaywallPlan? planOf(Package? package) => package == null
        ? null
        : (
            package: package,
            price: package.storeProduct.price,
            currency: package.storeProduct.currencyCode,
          );
    _annual.value = planOf(offering.annual) ?? _annual.value;
    _weekly.value = planOf(offering.weekly) ?? _weekly.value;
  }

  void _toast(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _continue() async {
    final plan = _annualSelected.value ? _annual.value : _weekly.value;
    final package = plan.package;
    if (package == null) {
      _toast(context.l10n.paywallUnavailable);
      return;
    }
    final planName = _annualSelected.value
        ? PaywallPlanName.annual
        : PaywallPlanName.weekly;
    Analytics.purchaseStart(planName);
    _busy.value = true;
    final outcome = await ProStore().purchase(package);
    switch (outcome) {
      case PurchaseOutcome.purchased:
        Analytics.purchaseDone(planName);
      case PurchaseOutcome.cancelled:
        Analytics.purchaseFail(planName, PurchaseFailure.cancelled);
      case PurchaseOutcome.failed:
      case PurchaseOutcome.unavailable:
        Analytics.purchaseFail(planName, PurchaseFailure.error);
    }
    if (!mounted) return;
    _busy.value = false;
    switch (outcome) {
      case PurchaseOutcome.purchased:
        Navigator.of(context).pop();
      case PurchaseOutcome.cancelled:
        break;
      case PurchaseOutcome.failed:
        _toast(context.l10n.paywallPurchaseFailed);
      case PurchaseOutcome.unavailable:
        _toast(context.l10n.paywallUnavailable);
    }
  }

  Future<void> _restore() async {
    if (!ProStore().isAvailable) {
      _toast(context.l10n.paywallUnavailable);
      return;
    }
    _busy.value = true;
    final restored = await ProStore().restore();
    Analytics.restoreDone(pro: restored);
    if (!mounted) return;
    _busy.value = false;
    if (restored) {
      Navigator.of(context).pop();
    } else {
      _toast(context.l10n.paywallRestoreNone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    String money(PaywallPlan plan, double amount) =>
        NumberFormat.simpleCurrency(
          locale: locale,
          name: plan.currency,
        ).format(amount);
    final scanner = widget.scanner;
    final local = scanner?.freeableBytes.value ?? 0;
    final cloud = scanner?.freeableCloudBytes.value ?? 0;
    final summaries = scanner?.summaries.value ?? const {};
    final copies =
        (summaries[CategoryId.duplicates]?.count ?? 0) +
        (summaries[CategoryId.screenshots]?.count ?? 0);
    final footerStyle = AppTextStyles.caption.copyWith(fontSize: 11);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: AppLayout.isTablet(context)
                ? const BoxConstraints(
                    maxWidth: AppLayout.tabletPaywallWidth,
                    maxHeight: AppLayout.tabletPaywallHeight,
                  )
                : const BoxConstraints(),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8, top: 4),
                    child: SizedBox.square(
                      dimension: 44,
                      child: IconButton(
                        key: const Key('paywall-close'),
                        tooltip: l10n.paywallClose,
                        onPressed: () => Navigator.of(context).pop(),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.background,
                        ),
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                    children: [
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/brand/pickfew_icon_1024.png',
                            width: 64,
                            height: 64,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.paywallTitle,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.largeTitle.copyWith(fontSize: 22),
                      ),
                      if (local > 0 || cloud > 0 || copies > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              if (local > 0 || cloud > 0)
                                Expanded(
                                  child: _FoundTile(
                                    value: MediaItem.formatSize(
                                      local > 0 ? local : cloud,
                                    ),
                                    label: local <= 0
                                        ? l10n.paywallCloud
                                        : cloud > 0
                                        ? l10n.paywallCloudExtra(
                                            MediaItem.formatSize(cloud),
                                          )
                                        : l10n.paywallFreeable,
                                  ),
                                ),
                              if ((local > 0 || cloud > 0) && copies > 0)
                                const SizedBox(width: 8),
                              if (copies > 0)
                                Expanded(
                                  child: _FoundTile(
                                    value: NumberFormat.decimalPattern(
                                      locale,
                                    ).format(copies),
                                    label: l10n.paywallCopiesAndPrints,
                                  ),
                                ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(height: 12),
                      for (final benefit in [
                        l10n.paywallBenefitUnlimited,
                        l10n.paywallBenefitBatch,
                        l10n.paywallBenefitVideos,
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  benefit,
                                  style: AppTextStyles.body.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          _annual,
                          _weekly,
                          _annualSelected,
                        ]),
                        builder: (context, _) {
                          final annual = _annual.value;
                          final weekly = _weekly.value;
                          return Column(
                            children: [
                              _PlanRow(
                                key: const Key('plan-annual'),
                                selected: _annualSelected.value,
                                tag: l10n.paywallBestValue,
                                title: l10n.paywallAnnual,
                                subtitle: l10n.paywallAnnualPrice(
                                  money(annual, annual.price),
                                ),
                                price: money(annual, annual.price / 52),
                                onTap: () => _annualSelected.value = true,
                              ),
                              const SizedBox(height: 10),
                              _PlanRow(
                                key: const Key('plan-weekly'),
                                selected: !_annualSelected.value,
                                title: l10n.paywallWeekly,
                                subtitle: l10n.paywallWeeklyTrial(
                                  money(weekly, weekly.price),
                                ),
                                price: money(weekly, weekly.price),
                                onTap: () => _annualSelected.value = false,
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: ValueListenableBuilder(
                    valueListenable: _busy,
                    builder: (context, busy, _) => Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton(
                            onPressed: busy ? null : _continue,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: busy
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.surface,
                                    ),
                                  )
                                : Text(
                                    l10n.paywallContinue,
                                    style: AppTextStyles.title.copyWith(
                                      color: AppColors.surface,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.paywallFooter(
                            defaultTargetPlatform == TargetPlatform.android
                                ? 'Google Play'
                                : 'App Store',
                          ),
                          textAlign: TextAlign.center,
                          style: footerStyle,
                        ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            for (final (label, onTap) in [
                              (l10n.paywallRestore, busy ? null : _restore),
                              (
                                l10n.paywallTerms,
                                () => launchUrl(Uri.parse(termsUrl)),
                              ),
                              (
                                l10n.paywallPrivacy,
                                () => launchUrl(Uri.parse(privacyUrl)),
                              ),
                            ])
                              TextButton(
                                onPressed: onTap,
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.textSecondary,
                                  textStyle: footerStyle,
                                  minimumSize: const Size(44, 36),
                                ),
                                child: Text(label),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FoundTile extends StatelessWidget {
  const _FoundTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Column(
          children: [
            Text(
              value,
              style: AppTextStyles.title.copyWith(color: AppColors.primary),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.onTap,
    this.tag,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final String price;
  final VoidCallback onTap;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
              decoration: BoxDecoration(
                color: selected ? AppColors.primarySoft : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.separator,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTextStyles.title.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 2),
                        Text(subtitle, style: AppTextStyles.caption),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        price,
                        style: AppTextStyles.body.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        context.l10n.paywallPerWeek,
                        style: AppTextStyles.caption.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (tag != null)
              Positioned(
                top: -9,
                left: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: Text(
                      tag!,
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.surface,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
