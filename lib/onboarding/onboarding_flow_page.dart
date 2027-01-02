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
        surfaceContainer: Color(0xFF1A1E28),
        cardSurface: Color(0xFF11141C),
        safeBg: Color(0xFF12261C),
        safeFg: Color(0xFF4CC38A),
        cautionBg: Color(0xFF2B2110),
        cautionFg: Color(0xFFE5A93B),
        highBg: Color(0xFF2E1517),
        highFg: Color(0xFFE5484D),
        tipBg: Color(0xFF1A1E28),
        tipAccent: Color(0xFF8AB4F8),
      );
    }
    return const _OnboardingPalette(
      surfaceContainer: Color(0xFFECEFF4),
      cardSurface: Color(0xFFFFFFFF),
      safeBg: Color(0xFFECFDF3),
      safeFg: Color(0xFF16A34A),
      cautionBg: Color(0xFFFEF7E6),
      cautionFg: Color(0xFFB45309),
      highBg: Color(0xFFFEF2F2),
      highFg: Color(0xFFDC2626),
      tipBg: Color(0xFFECEFF4),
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
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.cardSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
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
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.surfaceContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Meet Sniffy',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Your calm scam-sniffing sidekick — not a bulky VPN',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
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
                        alignment: WrapAlignment.start,
                        children: [
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.medical_services_outlined,
                            label: 'Digital first-aid kit',
                          ),
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.qr_code_scanner_rounded,
                            label: 'Links & QR',
                          ),
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.security_rounded,
                            label: 'Breach & safety tools',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Even Chrome & Safari miss brand-new text scams',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Scammers spin up fake AusPost, Linkt, and bank links faster than browser blocklists catch up. Give yourself — and your family — a calm way to check before you tap.',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                _PrivacyTrustStrip(palette: palette),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onNext,
            child: const Text(
              'See what browsers miss',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: palette.safeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.safeFg.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.verified_user_outlined, size: 18, color: palette.safeFg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'No VPN · No SMS reading · No account required',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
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
                  'Watch Sniffy catch what browsers miss',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Brand-new SMS scams often look clean to browser blocklists for hours. Tap below to watch Sniffy inspect a pretend AusPost text before you open it.',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.sms_outlined,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pretend scam text (safe demo)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(8),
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
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: palette.surfaceContainer,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: colorScheme.outlineVariant,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: palette.cautionFg,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Browser blocklists: too new to flag yet',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w400,
                                                  color: colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: palette.highFg,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Sniffy: caught fake AusPost before you opened it',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w500,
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
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: isScanningDemo ? null : onRunDemo,
              icon: const Icon(Icons.pets_rounded, size: 18),
              label: Text(
                isScanningDemo ? 'Sniffing link…' : 'Sniff this fake text',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          else
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onContinue,
              child: const Text(
                'Protect my family',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Sniffy is checking this link…',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.highFg.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: palette.highBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: palette.highFg,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sniffy caught a scam',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: palette.highFg,
                        ),
                      ),
                      Text(
                        'auspost-parcel-redelivery.example',
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: palette.highFg,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'This sample link mimics an Australia Post parcel redelivery scam registered 2 days ago. When a real text arrives, Sniffy flags it just like this before you tap.',
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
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
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (limitNotice != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceContainer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: palette.tipAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              limitNotice!,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    'Stop getting “Is this safe?” texts',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 15,
                        color: palette.safeFg,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'No VPN · No SMS reading · No account required',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Both Pro plans include',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final item in [
                    'Unlimited deep scam scans & redirect checks',
                    'Instant SMS, email & QR link checks',
                    if (showBreachAlerts)
                      'Weekly Breach Alerts (email push notifications)',
                    'Australian scam & first-aid guides',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: palette.safeFg,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.28,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  _PlanCard(
                    palette: palette,
                    title: 'Sniffy Family',
                    price: familyPrice,
                    highlightNote: 'Less than A\$7 per person/year',
                    subtitle: showBreachAlerts
                        ? 'Up to 5 phones · 5 emails monitored'
                        : 'Up to 5 phones · Unlimited deep scans',
                    badge: 'Best value',
                    featured: true,
                    selected: selectedPlan == SubscriptionPlan.family,
                    onTap: isBusy
                        ? () {}
                        : () => onSelectPlan(SubscriptionPlan.family),
                  ),
                  const SizedBox(height: 8),
                  _PlanCard(
                    palette: palette,
                    title: 'Sniffy Personal',
                    price: personalPrice,
                    subtitle: showBreachAlerts
                        ? '1 phone · 1 email monitored'
                        : '1 phone · Unlimited deep scans',
                    selected: selectedPlan == SubscriptionPlan.personal,
                    onTap: isBusy
                        ? () {}
                        : () => onSelectPlan(SubscriptionPlan.personal),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: isBusy ? null : onStartTrial,
            child: isPurchasing
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : Text(
                    selectedPlan == SubscriptionPlan.family
                        ? 'Get Sniffy Family — $familyPrice'
                        : 'Get Sniffy Personal — $personalPrice',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            selectedPlan == SubscriptionPlan.family
                ? 'Billed yearly · Up to 5 phones · Cancel anytime'
                : 'Billed yearly · Cancel anytime in Settings',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.onSurfaceVariant,
              minimumSize: const Size.fromHeight(32),
              padding: const EdgeInsets.symmetric(vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: isBusy ? null : onContinueFree,
            child: const Text(
              'Continue with Free Plan (5 sniffs/mo)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            children: [
              if (onRestorePurchases != null) ...[
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.onSurfaceVariant,
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: isBusy ? null : onRestorePurchases,
                  child: Text(
                    isRestoring ? 'Restoring…' : 'Restore',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                Text(
                  '·',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant,
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => launchUrl(
                  Uri.parse('https://linksniff.app/privacy'),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text(
                  'Privacy Policy',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
              Text(
                '·',
                style: TextStyle(
                  fontSize: 11.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant,
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => launchUrl(
                  Uri.parse('https://linksniff.app/terms'),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text(
                  'Terms of Use',
                  style: TextStyle(fontSize: 11.5),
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
    this.highlightNote,
    required this.subtitle,
    this.badge,
    this.featured = false,
    required this.selected,
    required this.onTap,
  });

  final _OnboardingPalette palette;
  final String title;
  final String price;
  final String? highlightNote;
  final String subtitle;
  final String? badge;
  final bool featured;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = colorScheme.primary.withValues(
      alpha: isDark ? 0.12 : 0.05,
    );

    return Material(
      color: selected
          ? (featured ? selectedBg : palette.cardSurface)
          : (featured ? palette.cardSurface : palette.surfaceContainer),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: featured ? 12 : 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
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
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: featured ? 16 : 15,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                height: 1,
                                color: colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Text(
                          price,
                          style: TextStyle(
                            fontSize: featured ? 18 : 16,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                        if (highlightNote != null)
                          Text(
                            highlightNote!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: colorScheme.primary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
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
    );
  }
}
