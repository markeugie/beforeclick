import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

enum SubscriptionPlan {
  personal,
  family,
}

class OnboardingFlowPage extends StatefulWidget {
  const OnboardingFlowPage({
    super.key,
    required this.onContinueFree,
    required this.onStartTrial,
    required this.onOpenShareSheetToPin,
    this.onSkippedPin,
    this.demoScanTrigger,
    this.onShareSheetCompleted,
    this.demoScanningCardBuilder,
    this.demoResultCardBuilder,
    this.onRestorePurchases,
    this.familyPriceLabel,
    this.personalPriceLabel,
    this.showBreachAlerts = false,
    this.isPurchasing = false,
    this.isRestoring = false,
  });

  static const demoScamCheckUrl = 'https://linksniff.app/demo-scam-check';
  static const sniffyHeroAsset = 'assets/onboarding/sniffy_hero.png';

  final VoidCallback onContinueFree;
  final void Function(SubscriptionPlan plan) onStartTrial;
  final Future<bool> Function(String demoUrl) onOpenShareSheetToPin;
  final VoidCallback? onSkippedPin;
  final ValueListenable<int>? demoScanTrigger;
  final VoidCallback? onShareSheetCompleted;
  final WidgetBuilder? demoScanningCardBuilder;
  final WidgetBuilder? demoResultCardBuilder;
  final VoidCallback? onRestorePurchases;
  final String? familyPriceLabel;
  final String? personalPriceLabel;
  final bool showBreachAlerts;
  final bool isPurchasing;
  final bool isRestoring;

  @override
  State<OnboardingFlowPage> createState() => _OnboardingFlowPageState();
}

class _OnboardingFlowPageState extends State<OnboardingFlowPage> {
  final _pageController = PageController();
  int _currentPage = 0;

  bool _isScanningInstantDemo = false;
  bool _hasScannedInstantDemo = false;
  int _lastSeenTrigger = 0;
  SubscriptionPlan _selectedPlan = SubscriptionPlan.family;
  Timer? _instantScanTimer;

  static const _totalPages = 3;

  @override
  void initState() {
    super.initState();
    _lastSeenTrigger = widget.demoScanTrigger?.value ?? 0;
    widget.demoScanTrigger?.addListener(_onExternalDemoTrigger);
  }

  @override
  void didUpdateWidget(covariant OnboardingFlowPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.demoScanTrigger != widget.demoScanTrigger) {
      oldWidget.demoScanTrigger?.removeListener(_onExternalDemoTrigger);
      _lastSeenTrigger = widget.demoScanTrigger?.value ?? 0;
      widget.demoScanTrigger?.addListener(_onExternalDemoTrigger);
    }
  }

  @override
  void dispose() {
    widget.demoScanTrigger?.removeListener(_onExternalDemoTrigger);
    _instantScanTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _onExternalDemoTrigger() {
    final trigger = widget.demoScanTrigger?.value ?? 0;
    if (trigger == _lastSeenTrigger || !mounted) return;
    _lastSeenTrigger = trigger;
    widget.onShareSheetCompleted?.call();
    if (_currentPage != 1) {
      _goToPage(1);
    }
    _runInstantDemoScan();
  }

  void _goToPage(int page) {
    if (!mounted) return;
    setState(() {
      _currentPage = page;
    });
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _runInstantDemoScan() {
    if (_isScanningInstantDemo) return;
    _instantScanTimer?.cancel();
    setState(() {
      _isScanningInstantDemo = true;
      _hasScannedInstantDemo = false;
    });
    _instantScanTimer = Timer(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      setState(() {
        _isScanningInstantDemo = false;
        _hasScannedInstantDemo = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = _OnboardingPalette.of(context);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 4),
              child: Row(
                children: [
                  if (_currentPage > 0)
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => _goToPage(_currentPage - 1),
                      icon: const Icon(Icons.arrow_back_rounded),
                    )
                  else
                    const SizedBox(width: 48, height: 48),
                  Expanded(
                    child: Row(
                      children: [
                        for (var i = 0; i < _totalPages; i++)
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              height: 4,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i <= _currentPage
                                    ? colorScheme.primary
                                    : colorScheme.outlineVariant,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _MeetSniffyStep(
                    palette: palette,
                    onNext: () => _goToPage(1),
                  ),
                  _InstantDemoStep(
                    palette: palette,
                    isScanningDemo: _isScanningInstantDemo,
                    hasScannedDemo: _hasScannedInstantDemo,
                    demoScanningCardBuilder: widget.demoScanningCardBuilder,
                    demoResultCardBuilder: widget.demoResultCardBuilder,
                    onRunDemo: _runInstantDemoScan,
                    onContinue: () => _goToPage(2),
                  ),
                  _PaywallStep(
                    palette: palette,
                    selectedPlan: _selectedPlan,
                    familyPriceLabel: widget.familyPriceLabel,
                    personalPriceLabel: widget.personalPriceLabel,
                    showBreachAlerts: widget.showBreachAlerts,
                    isPurchasing: widget.isPurchasing,
                    isRestoring: widget.isRestoring,
                    onSelectPlan: (plan) {
                      setState(() {
                        _selectedPlan = plan;
                      });
                    },
                    onStartTrial: () => widget.onStartTrial(_selectedPlan),
                    onContinueFree: widget.onContinueFree,
                    onRestorePurchases: widget.onRestorePurchases,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({
    super.key,
    required this.onContinueFree,
    required this.onStartTrial,
    this.onRestorePurchases,
    this.limitNotice,
    this.familyPriceLabel,
    this.personalPriceLabel,
    this.showBreachAlerts = false,
    this.isPurchasing = false,
    this.isRestoring = false,
  });

  final VoidCallback onContinueFree;
  final void Function(SubscriptionPlan plan) onStartTrial;
  final VoidCallback? onRestorePurchases;
  final String? limitNotice;
  final String? familyPriceLabel;
  final String? personalPriceLabel;
  final bool showBreachAlerts;
  final bool isPurchasing;
  final bool isRestoring;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  SubscriptionPlan _selectedPlan = SubscriptionPlan.family;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = _OnboardingPalette.of(context);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close',
                    onPressed: widget.onContinueFree,
                    icon: const Icon(Icons.close_rounded),
                  ),
                  const Spacer(),
                ],
              ),
            ),
            Expanded(
              child: _PaywallStep(
                palette: palette,
                limitNotice: widget.limitNotice,
                selectedPlan: _selectedPlan,
                familyPriceLabel: widget.familyPriceLabel,
                personalPriceLabel: widget.personalPriceLabel,
                showBreachAlerts: widget.showBreachAlerts,
                isPurchasing: widget.isPurchasing,
                isRestoring: widget.isRestoring,
                onSelectPlan: (plan) {
                  setState(() {
                    _selectedPlan = plan;
                  });
                },
                onStartTrial: () => widget.onStartTrial(_selectedPlan),
                onContinueFree: widget.onContinueFree,
                onRestorePurchases: widget.onRestorePurchases,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPalette {
  const _OnboardingPalette({
    required this.surfaceContainer,
    required this.cardSurface,
    required this.safeBg,
    required this.safeFg,
    required this.cautionBg,
    required this.cautionFg,
    required this.highBg,
    required this.highFg,
    required this.tipBg,
    required this.tipAccent,
  });

  final Color surfaceContainer;
  final Color cardSurface;
  final Color safeBg;
  final Color safeFg;
  final Color cautionBg;
  final Color cautionFg;
  final Color highBg;
  final Color highFg;
  final Color tipBg;
  final Color tipAccent;

  static _OnboardingPalette of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const _OnboardingPalette(
        surfaceContainer: Color(0xFF1E242B),
        cardSurface: Color(0xFF14181D),
        safeBg: Color(0xFF132D1B),
        safeFg: Color(0xFF81C995),
        cautionBg: Color(0xFF33260F),
        cautionFg: Color(0xFFFDD663),
        highBg: Color(0xFF3B1514),
        highFg: Color(0xFFF28B82),
        tipBg: Color(0xFF192434),
        tipAccent: Color(0xFF8AB4F8),
      );
    }
    return const _OnboardingPalette(
      surfaceContainer: Color(0xFFF0F4F9),
      cardSurface: Color(0xFFFFFFFF),
      safeBg: Color(0xFFE6F4EA),
      safeFg: Color(0xFF137333),
      cautionBg: Color(0xFFFEF7E0),
      cautionFg: Color(0xFFB06000),
      highBg: Color(0xFFFCE8E6),
      highFg: Color(0xFFC5221F),
      tipBg: Color(0xFFE8F0FE),
      tipAccent: Color(0xFF0B57D0),
    );
  }
}

class _MeetSniffyStep extends StatelessWidget {
  const _MeetSniffyStep({
    required this.palette,
    required this.onNext,
  });

  final _OnboardingPalette palette;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.tipBg,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: SizedBox(
                                  width: 84,
                                  height: 84,
                                  child: Image.asset(
                                    OnboardingFlowPage.sniffyHeroAsset,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Image.asset(
                                      'assets/icon/linksniff_icon.png',
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: -6,
                                bottom: -6,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: palette.cardSurface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: colorScheme.primary
                                          .withValues(alpha: 0.25),
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.08),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.saved_search_rounded,
                                    size: 18,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.cardSurface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: colorScheme.primary
                                          .withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.pets_rounded,
                                        size: 14,
                                        color: colorScheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Meet Sniffy',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Your calm scam-sniffing sidekick — not a bulky VPN.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    height: 1.3,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.medical_services_outlined,
                            label: 'Digital First-Aid Kit',
                          ),
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.qr_code_scanner_rounded,
                            label: 'Links & QR',
                          ),
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.security_rounded,
                            label: 'Breach & Safety Tools',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Even Chrome & Safari miss brand-new text scams.',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    height: 1.18,
                    letterSpacing: -0.5,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Scammers spin up fake AusPost, Linkt, and bank links faster than browser blocklists catch up. Give yourself — and your family — a calm way to check before you tap.',
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 1.45,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                _PrivacyTrustStrip(palette: palette),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: const StadiumBorder(),
            ),
            onPressed: onNext,
            child: const Text(
              'See What Browsers Miss',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({
    required this.palette,
    required this.icon,
    required this.label,
  });

  final _OnboardingPalette palette;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorScheme.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyTrustStrip extends StatelessWidget {
  const _PrivacyTrustStrip({
    required this.palette,
  });

  final _OnboardingPalette palette;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: palette.safeBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.safeFg.withValues(alpha: 0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_rounded, size: 20, color: palette.safeFg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No VPN · No SMS reading · No account required',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstantDemoStep extends StatelessWidget {
  const _InstantDemoStep({
    required this.palette,
    required this.isScanningDemo,
    required this.hasScannedDemo,
    this.demoScanningCardBuilder,
    this.demoResultCardBuilder,
    required this.onRunDemo,
    required this.onContinue,
  });

  final _OnboardingPalette palette;
  final bool isScanningDemo;
  final bool hasScannedDemo;
  final WidgetBuilder? demoScanningCardBuilder;
  final WidgetBuilder? demoResultCardBuilder;
  final VoidCallback onRunDemo;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                Text(
                  'Watch Sniffy catch what browsers miss.',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Brand-new SMS scams often look clean to browser blocklists for hours. Tap below to watch Sniffy inspect a pretend AusPost text before you open it.',
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 1.45,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.sms_outlined,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pretend scam text (safe demo)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: Text(
                          '“AusPost: Your parcel is on hold. Pay \$2.99 redelivery fee at auspost-parcel-redelivery.example”',
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  child: isScanningDemo
                      ? KeyedSubtree(
                          key: const ValueKey('instant_demo_scanning'),
                          child: demoScanningCardBuilder?.call(context) ??
                              _ScanningSampleIndicator(palette: palette),
                        )
                      : hasScannedDemo
                          ? KeyedSubtree(
                              key: const ValueKey('instant_demo_verdict'),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: palette.surfaceContainer,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: colorScheme.outlineVariant,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.schedule_rounded,
                                              size: 18,
                                              color: palette.cautionFg,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Browser blocklists: Too new to flag yet',
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.shield_rounded,
                                              size: 18,
                                              color: palette.highFg,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Sniffy: Caught fake AusPost before you opened it',
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: palette.highFg,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  demoResultCardBuilder?.call(context) ??
                                      _SniffyDemoVerdictCard(palette: palette),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('instant_demo_idle'),
                            ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!hasScannedDemo)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
              ),
              onPressed: isScanningDemo ? null : onRunDemo,
              icon: const Icon(Icons.pets_rounded, size: 20),
              label: Text(
                isScanningDemo ? 'Sniffing link…' : 'Sniff This Fake Text',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
              ),
              onPressed: onContinue,
              child: const Text(
                'Protect My Family',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScanningSampleIndicator extends StatelessWidget {
  const _ScanningSampleIndicator({
    required this.palette,
  });

  final _OnboardingPalette palette;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Sniffy is checking this link...',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: const LinearProgressIndicator(minHeight: 4),
          ),
        ],
      ),
    );
  }
}

class _SniffyDemoVerdictCard extends StatelessWidget {
  const _SniffyDemoVerdictCard({
    required this.palette,
  });

  final _OnboardingPalette palette;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.highFg.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: palette.highBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.gpp_bad_rounded,
                  color: palette.highFg,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sniffy caught a scam!',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.highFg,
                        ),
                      ),
                      Text(
                        'Simulated AusPost demo link',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.highFg,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'This sample link mimics an Australia Post parcel redelivery scam registered 2 days ago. When a real text arrives, Sniffy flags it just like this before you tap.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaywallStep extends StatelessWidget {
  const _PaywallStep({
    required this.palette,
    this.limitNotice,
    required this.selectedPlan,
    required this.onSelectPlan,
    required this.onStartTrial,
    required this.onContinueFree,
    this.onRestorePurchases,
    this.familyPriceLabel,
    this.personalPriceLabel,
    this.showBreachAlerts = false,
    this.isPurchasing = false,
    this.isRestoring = false,
  });

  final _OnboardingPalette palette;
  final String? limitNotice;
  final SubscriptionPlan selectedPlan;
  final void Function(SubscriptionPlan plan) onSelectPlan;
  final VoidCallback onStartTrial;
  final VoidCallback onContinueFree;
  final VoidCallback? onRestorePurchases;
  final String? familyPriceLabel;
  final String? personalPriceLabel;
  final bool showBreachAlerts;
  final bool isPurchasing;
  final bool isRestoring;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final familyPrice = familyPriceLabel ?? '\$34.99/yr AUD';
    final personalPrice = personalPriceLabel ?? '\$19.99/yr AUD';
    final isBusy = isPurchasing || isRestoring;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                if (limitNotice != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.tipBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: palette.tipAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            limitNotice!,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: palette.tipBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.medical_services_outlined,
                          size: 16,
                          color: palette.tipAccent,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Digital First-Aid Kit',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.tipAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Stop getting “Is this safe?” texts.',
                  style: TextStyle(
                    fontSize: 25.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Give Mom, Dad, and your whole family one calm button to check brand-new scams before they tap — less than A\$7 per person/year on Family.',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.42,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                _PrivacyTrustStrip(palette: palette),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Both Pro plans include:',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final item in [
                        'Unlimited deep scam scans & redirect checks',
                        'Instant SMS, email & QR link checks',
                        if (showBreachAlerts)
                          'Weekly Breach Alerts (email push notifications)',
                        'Australian scam & first-aid guides',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 17,
                                color: palette.safeFg,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _PlanCard(
                  palette: palette,
                  title: 'Sniffy Family',
                  price: familyPrice,
                  subtitle: showBreachAlerts
                      ? 'Up to 5 family members · 5 emails monitored'
                      : 'Up to 5 family members · Unlimited deep scans',
                  badge: 'BEST VALUE',
                  selected: selectedPlan == SubscriptionPlan.family,
                  onTap: isBusy
                      ? () {}
                      : () => onSelectPlan(SubscriptionPlan.family),
                ),
                const SizedBox(height: 12),
                _PlanCard(
                  palette: palette,
                  title: 'Sniffy Personal',
                  price: personalPrice,
                  subtitle: showBreachAlerts
                      ? 'For 1 person · 1 email monitored'
                      : 'For 1 person · Unlimited deep scans',
                  selected: selectedPlan == SubscriptionPlan.personal,
                  onTap: isBusy
                      ? () {}
                      : () => onSelectPlan(SubscriptionPlan.personal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: const StadiumBorder(),
            ),
            onPressed: isBusy ? null : onStartTrial,
            child: isPurchasing
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : Text(
                    selectedPlan == SubscriptionPlan.family
                        ? 'Get Sniffy Family — $familyPrice'
                        : 'Get Sniffy Personal — $personalPrice',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            selectedPlan == SubscriptionPlan.family
                ? 'Billed yearly. Share with up to 5 family members. Cancel anytime.'
                : 'Billed yearly. Cancel anytime in Settings.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.onSurfaceVariant,
              minimumSize: const Size.fromHeight(44),
            ),
            onPressed: isBusy ? null : onContinueFree,
            child: const Text(
              'Continue with Free Plan (5 sniffs/mo)',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (onRestorePurchases != null)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.onSurfaceVariant,
                minimumSize: const Size.fromHeight(36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: isBusy ? null : onRestorePurchases,
              child: Text(
                isRestoring ? 'Restoring Purchases…' : 'Restore Purchases',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          const SizedBox(height: 2),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => launchUrl(
                  Uri.parse('https://linksniff.app/privacy'),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text(
                  'Privacy Policy',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
              Text(
                '·',
                style: TextStyle(
                  fontSize: 12.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => launchUrl(
                  Uri.parse('https://linksniff.app/terms'),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text(
                  'Terms of Use',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.palette,
    required this.title,
    required this.price,
    required this.subtitle,
    this.badge,
    required this.selected,
    required this.onTap,
  });

  final _OnboardingPalette palette;
  final String title;
  final String price;
  final String subtitle;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: selected ? palette.tipBg : palette.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.outlineVariant,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: selected
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          price,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 14,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (badge != null)
          Positioned(
            top: -10,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badge!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  color: colorScheme.onPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
