import 'dart:async';

import 'package:flutter/material.dart';

enum SubscriptionPlan {
  annual,
  lifetime,
}

class OnboardingFlowPage extends StatefulWidget {
  const OnboardingFlowPage({
    super.key,
    required this.onContinueFree,
    required this.onStartTrial,
    required this.onOpenShareSheetGuide,
    required this.onPasteOwnLink,
  });

  final VoidCallback onContinueFree;
  final void Function(SubscriptionPlan plan) onStartTrial;
  final Future<void> Function() onOpenShareSheetGuide;
  final VoidCallback onPasteOwnLink;

  @override
  State<OnboardingFlowPage> createState() => _OnboardingFlowPageState();
}

class _OnboardingFlowPageState extends State<OnboardingFlowPage> {
  final _pageController = PageController();
  int _currentPage = 0;

  bool _isScanning = false;
  bool _hasScanned = false;
  int _selectedDemoIndex = 0;
  SubscriptionPlan _selectedPlan = SubscriptionPlan.lifetime;
  Timer? _scanTimer;

  static const _totalPages = 4;

  @override
  void dispose() {
    _scanTimer?.cancel();
    _pageController.dispose();
    super.dispose();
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

  void _handleSelectDemo(int index) {
    if (_isScanning || _selectedDemoIndex == index) return;
    _scanTimer?.cancel();
    setState(() {
      _selectedDemoIndex = index;
      _hasScanned = false;
    });
  }

  void _handleRunDemo() {
    if (_isScanning) return;
    _scanTimer?.cancel();
    setState(() {
      _isScanning = true;
      _hasScanned = false;
    });
    _scanTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _hasScanned = true;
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
                  _IntroValueStep(
                    palette: palette,
                    onNext: () => _goToPage(1),
                  ),
                  _PrivacyComparisonStep(
                    palette: palette,
                    onContinue: () => _goToPage(2),
                  ),
                  _InstantTryDemoStep(
                    palette: palette,
                    selectedDemoIndex: _selectedDemoIndex,
                    isScanning: _isScanning,
                    hasScanned: _hasScanned,
                    onSelectDemo: _handleSelectDemo,
                    onRunDemo: _handleRunDemo,
                    onPasteOwnLink: widget.onPasteOwnLink,
                    onOpenShareSheetGuide: widget.onOpenShareSheetGuide,
                    onContinue: () => _goToPage(3),
                  ),
                  _PaywallStep(
                    palette: palette,
                    selectedPlan: _selectedPlan,
                    onSelectPlan: (plan) {
                      setState(() {
                        _selectedPlan = plan;
                      });
                    },
                    onStartTrial: () => widget.onStartTrial(_selectedPlan),
                    onContinueFree: widget.onContinueFree,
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
    this.limitNotice,
  });

  final VoidCallback onContinueFree;
  final void Function(SubscriptionPlan plan) onStartTrial;
  final String? limitNotice;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  SubscriptionPlan _selectedPlan = SubscriptionPlan.lifetime;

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
                onSelectPlan: (plan) {
                  setState(() {
                    _selectedPlan = plan;
                  });
                },
                onStartTrial: () => widget.onStartTrial(_selectedPlan),
                onContinueFree: widget.onContinueFree,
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

class _IntroValueStep extends StatelessWidget {
  const _IntroValueStep({
    required this.palette,
    required this.onNext,
  });

  final _OnboardingPalette palette;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 34,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: colorScheme.outlineVariant),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/icon/linksniff_icon.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.link_rounded,
                            label: 'Links',
                          ),
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.qr_code_scanner_rounded,
                            label: 'QR codes',
                          ),
                          _FeaturePill(
                            palette: palette,
                            icon: Icons.ios_share_rounded,
                            label: 'Share Sheet',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Catch scam links before you tap.',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    height: 1.18,
                    letterSpacing: -0.5,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Check any suspicious link or QR code before you open it.',
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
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
            onPressed: onNext,
            child: const Text(
              'Next',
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyComparisonStep extends StatelessWidget {
  const _PrivacyComparisonStep({
    required this.palette,
    required this.onContinue,
  });

  final _OnboardingPalette palette;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    const comparisons = [
      (label: 'No VPN', othersLabel: 'Always-on VPN'),
      (label: 'No SMS snooping', othersLabel: 'Reads your texts'),
      (label: 'No account required', othersLabel: 'Sign-up & login'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                Text(
                  'Protection without the bloat.',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Other security apps route all your traffic through a VPN or read your text messages. LinkSniff stays completely out of your way—it only inspects the exact link you choose to share.',
                  style: TextStyle(
                    fontSize: 16.5,
                    height: 1.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: palette.surfaceContainer,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Big Suites',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                              for (var i = 0; i < comparisons.length; i++) ...[
                                if (i > 0) const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.cancel_rounded,
                                      size: 19,
                                      color: palette.highFg,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        comparisons[i].othersLabel,
                                        style: TextStyle(
                                          fontSize: 14,
                                          height: 1.3,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: palette.safeBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: palette.safeFg.withValues(alpha: 0.45),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'LinkSniff',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.safeFg,
                                ),
                              ),
                              const SizedBox(height: 12),
                              for (var i = 0; i < comparisons.length; i++) ...[
                                if (i > 0) const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 19,
                                      color: palette.safeFg,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        comparisons[i].label,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          height: 1.3,
                                          color: colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.tipBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 20,
                        color: palette.tipAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Offline checks stay 100% on your phone. Deep online scans only check the single link you tap.',
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.38,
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
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: const StadiumBorder(),
            ),
            onPressed: onContinue,
            child: const Text(
              'See How It Works',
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

typedef _ScamDemo = ({
  String chipLabel,
  String displayUrl,
  String sourceHint,
  String plainEnglishVerdict,
  List<String> reasons,
  String brandCheck,
  String domainAge,
});

const _scamDemos = <_ScamDemo>[
  (
    chipLabel: 'AusPost SMS',
    displayUrl: 'auspost-parcel-redelivery[.]com',
    sourceHint: 'Simulated parcel redelivery scam link',
    plainEnglishVerdict:
        'This looks like a fake Australia Post page trying to steal your card details. Do not tap or enter your info.',
    reasons: [
      'Flagged by Google Web Risk for social engineering',
      'Impersonates Australia Post on an unofficial domain',
      'Registered just 2 days ago — typical of hit-and-run scams',
    ],
    brandCheck: 'Impersonates Australia Post',
    domainAge: 'Registered 2 days ago',
  ),
  (
    chipLabel: 'Toll Notice',
    displayUrl: 'linkt-unpaid-toll-pay[.]top',
    sourceHint: 'Simulated unpaid road toll scam link',
    plainEnglishVerdict:
        'This pretends to be an unpaid toll alert, using a cheap throwaway domain to rush you into paying.',
    reasons: [
      'Uses a frequently abused top-level domain (.top)',
      'Mimics a road toll brand on an unofficial website',
      'Security certificate is suspicious or newly issued',
    ],
    brandCheck: 'Fake toll notice pattern',
    domainAge: 'Registered 1 day ago',
  ),
];

class _InstantTryDemoStep extends StatelessWidget {
  const _InstantTryDemoStep({
    required this.palette,
    required this.selectedDemoIndex,
    required this.isScanning,
    required this.hasScanned,
    required this.onSelectDemo,
    required this.onRunDemo,
    required this.onPasteOwnLink,
    required this.onOpenShareSheetGuide,
    required this.onContinue,
  });

  final _OnboardingPalette palette;
  final int selectedDemoIndex;
  final bool isScanning;
  final bool hasScanned;
  final void Function(int index) onSelectDemo;
  final VoidCallback onRunDemo;
  final VoidCallback onPasteOwnLink;
  final Future<void> Function() onOpenShareSheetGuide;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final demo = _scamDemos[selectedDemoIndex];

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                Text(
                  'Try it right now in 2 seconds.',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Share from WhatsApp, Messages, or Gmail—or scan a QR code at a parking meter or café.',
                  style: TextStyle(
                    fontSize: 16.5,
                    height: 1.45,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < _scamDemos.length; i++)
                      ChoiceChip(
                        label: Text(_scamDemos[i].chipLabel),
                        selected: i == selectedDemoIndex,
                        onSelected: isScanning ? null : (_) => onSelectDemo(i),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        demo.sourceHint,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.link_rounded,
                              size: 20,
                              color: hasScanned
                                  ? palette.highFg
                                  : colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                demo.displayUrl,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 36),
                            ),
                            onPressed: isScanning ? null : onPasteOwnLink,
                            icon: const Icon(
                              Icons.content_paste_rounded,
                              size: 16,
                            ),
                            label: const Text(
                              'Paste my own link',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 36),
                            ),
                            onPressed:
                                isScanning ? null : onOpenShareSheetGuide,
                            icon: const Icon(
                              Icons.ios_share_rounded,
                              size: 16,
                            ),
                            label: const Text(
                              'Pin to Share Sheet',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  child: isScanning
                      ? _ScanningSampleIndicator(
                          key: const ValueKey('sample_scanning'),
                          palette: palette,
                        )
                      : hasScanned
                          ? _SampleVerdictCard(
                              key: ValueKey('sample_verdict_$selectedDemoIndex'),
                              palette: palette,
                              demo: demo,
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('sample_idle'),
                            ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!hasScanned) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
              ),
              onPressed: isScanning ? null : onRunDemo,
              icon: Icon(
                isScanning
                    ? Icons.hourglass_top_rounded
                    : Icons.shield_outlined,
                size: 20,
              ),
              label: Text(
                isScanning ? 'Scanning link…' : 'Test a Real Scam Pattern',
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.onSurfaceVariant,
                minimumSize: const Size.fromHeight(40),
              ),
              onPressed: isScanning ? null : onContinue,
              child: const Text(
                'Skip demo',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
              ),
              onPressed: onContinue,
              child: const Text(
                'Continue',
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
    super.key,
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
        borderRadius: BorderRadius.circular(24),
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
                  'Scanning link…',
                  style: TextStyle(
                    fontSize: 18,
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
          const SizedBox(height: 12),
          Text(
            'Following redirects, checking HTTPS certificate, and querying Web Risk, URLhaus & domain age…',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SampleVerdictCard extends StatelessWidget {
  const _SampleVerdictCard({
    super.key,
    required this.palette,
    required this.demo,
  });

  final _OnboardingPalette palette;
  final _ScamDemo demo;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: palette.highBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                _TrafficLightBadge(palette: palette),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HIGH RISK — RED LIGHT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                          color: palette.highFg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Do not open this link.',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: palette.highFg,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.tipBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'In plain English',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.tipAccent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  demo.plainEnglishVerdict,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.4,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SampleCheckRow(
                  icon: Icons.warning_amber_rounded,
                  iconColor: palette.highFg,
                  text: 'Brand & lookalikes: ${demo.brandCheck}',
                ),
                const SizedBox(height: 6),
                _SampleCheckRow(
                  icon: Icons.new_releases_rounded,
                  iconColor: palette.highFg,
                  text: 'Domain age: ${demo.domainAge}',
                ),
                const SizedBox(height: 6),
                _SampleCheckRow(
                  icon: Icons.gpp_bad_rounded,
                  iconColor: palette.highFg,
                  text: 'Google Web Risk: Flagged pattern (simulated)',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'What we noticed',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          for (final reason in demo.reasons)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '•  ',
                    style: TextStyle(
                      fontSize: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      reason,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.38,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TrafficLightBadge extends StatelessWidget {
  const _TrafficLightBadge({required this.palette});

  final _OnboardingPalette palette;

  @override
  Widget build(BuildContext context) {
    final dim = Colors.black.withValues(alpha: 0.16);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.highFg.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LightDot(color: palette.highFg, glow: true),
          const SizedBox(height: 4),
          _LightDot(color: dim, glow: false),
          const SizedBox(height: 4),
          _LightDot(color: dim, glow: false),
        ],
      ),
    );
  }
}

class _LightDot extends StatelessWidget {
  const _LightDot({required this.color, required this.glow});

  final Color color;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: glow
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 6,
                ),
              ]
            : null,
      ),
    );
  }
}

class _SampleCheckRow extends StatelessWidget {
  const _SampleCheckRow({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ],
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
  });

  final _OnboardingPalette palette;
  final String? limitNotice;
  final SubscriptionPlan selectedPlan;
  final void Function(SubscriptionPlan plan) onSelectPlan;
  final VoidCallback onStartTrial;
  final VoidCallback onContinueFree;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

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
                          'Digital Emergency Kit',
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
                  'Keep LinkSniff ready for when you need it.',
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
                  "You don't buy an emergency kit expecting an emergency—you keep it on hand so you're prepared. You get 5 free deep online scans every month and unlimited offline checks forever.",
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 1.44,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                _PlanCard(
                  palette: palette,
                  title: 'Lifetime Unlock (Emergency Kit Pass)',
                  price: '\$19.99 AUD one-time',
                  subtitle: 'Pay once, protect your phone forever',
                  badge: 'BEST VALUE',
                  selected: selectedPlan == SubscriptionPlan.lifetime,
                  onTap: () => onSelectPlan(SubscriptionPlan.lifetime),
                ),
                const SizedBox(height: 12),
                _PlanCard(
                  palette: palette,
                  title: 'Pro (Annual)',
                  price: '\$9.99/yr AUD',
                  subtitle: 'Unlimited online scans + priority checks',
                  selected: selectedPlan == SubscriptionPlan.annual,
                  onTap: () => onSelectPlan(SubscriptionPlan.annual),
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
            onPressed: onStartTrial,
            child: Text(
              selectedPlan == SubscriptionPlan.lifetime
                  ? 'Unlock Lifetime — \$19.99 AUD'
                  : 'Get Pro — \$9.99/yr AUD',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            selectedPlan == SubscriptionPlan.lifetime
                ? 'One-time payment. No subscription or renewal.'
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
            onPressed: onContinueFree,
            child: const Text(
              'Continue with Free Plan (5 scans/mo)',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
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
