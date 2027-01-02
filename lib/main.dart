import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kReleaseMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:url_launcher/url_launcher.dart';

import 'onboarding/onboarding_flow_page.dart';
import 'services/breach_monitor_service.dart';
import 'services/domain_validator.dart';
import 'services/family_sharing_service.dart';
import 'widgets/breach_alerts_sheet.dart';
import 'widgets/family_sharing_sheet.dart';
import 'widgets/password_leak_check_sheet.dart';
import 'widgets/qr_scanner_page.dart';
import 'widgets/splash_loading_screen.dart';

void main() {
  runApp(const LinkSniffApp());
}

@immutable
class _AppSemanticColors extends ThemeExtension<_AppSemanticColors> {
  const _AppSemanticColors({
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
    required this.openedBadgeBg,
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
  final Color openedBadgeBg;

  static const light = _AppSemanticColors(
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
    openedBadgeBg: Color(0xFFECEFF4),
  );

  static const dark = _AppSemanticColors(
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
    openedBadgeBg: Color(0xFF1A1E28),
  );

  @override
  _AppSemanticColors copyWith({
    Color? surfaceContainer,
    Color? cardSurface,
    Color? safeBg,
    Color? safeFg,
    Color? cautionBg,
    Color? cautionFg,
    Color? highBg,
    Color? highFg,
    Color? tipBg,
    Color? tipAccent,
    Color? openedBadgeBg,
  }) {
    return _AppSemanticColors(
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      cardSurface: cardSurface ?? this.cardSurface,
      safeBg: safeBg ?? this.safeBg,
      safeFg: safeFg ?? this.safeFg,
      cautionBg: cautionBg ?? this.cautionBg,
      cautionFg: cautionFg ?? this.cautionFg,
      highBg: highBg ?? this.highBg,
      highFg: highFg ?? this.highFg,
      tipBg: tipBg ?? this.tipBg,
      tipAccent: tipAccent ?? this.tipAccent,
      openedBadgeBg: openedBadgeBg ?? this.openedBadgeBg,
    );
  }

  @override
  _AppSemanticColors lerp(
    covariant ThemeExtension<_AppSemanticColors>? other,
    double t,
  ) {
    if (other is! _AppSemanticColors) return this;
    return _AppSemanticColors(
      surfaceContainer:
          Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      safeBg: Color.lerp(safeBg, other.safeBg, t)!,
      safeFg: Color.lerp(safeFg, other.safeFg, t)!,
      cautionBg: Color.lerp(cautionBg, other.cautionBg, t)!,
      cautionFg: Color.lerp(cautionFg, other.cautionFg, t)!,
      highBg: Color.lerp(highBg, other.highBg, t)!,
      highFg: Color.lerp(highFg, other.highFg, t)!,
      tipBg: Color.lerp(tipBg, other.tipBg, t)!,
      tipAccent: Color.lerp(tipAccent, other.tipAccent, t)!,
      openedBadgeBg: Color.lerp(openedBadgeBg, other.openedBadgeBg, t)!,
    );
  }
}

extension _ThemeColorsExt on BuildContext {
  _AppSemanticColors get appColors =>
      Theme.of(this).extension<_AppSemanticColors>() ??
      _AppSemanticColors.light;
}

class LinkSniffApp extends StatefulWidget {
  const LinkSniffApp({
    super.key,
    this.validator,
    this.familySharingService,
    this.showSplash = true,
  });

  final DomainValidator? validator;
  final FamilySharingService? familySharingService;
  final bool showSplash;

  @override
  State<LinkSniffApp> createState() => _LinkSniffAppState();
}

class _LinkSniffAppState extends State<LinkSniffApp> {
  final _skipSplashTrigger = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _skipSplashTrigger.dispose();
    super.dispose();
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primaryBlue =
        isDark ? const Color(0xFF8AB4F8) : const Color(0xFF0B57D0);
    final surfaceBg =
        isDark ? const Color(0xFF0B0D14) : const Color(0xFFF5F7FA);
    final semantic = isDark ? _AppSemanticColors.dark : _AppSemanticColors.light;
    final inkPrimary =
        isDark ? const Color(0xFFEEF0F5) : const Color(0xFF111827);
    final inkSecondary =
        isDark ? const Color(0xFFA3A9B8) : const Color(0xFF4B5565);
    final hairline = inkPrimary.withValues(alpha: 0.08);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0B57D0),
      brightness: brightness,
      surface: surfaceBg,
    ).copyWith(
      primary: primaryBlue,
      onPrimary: isDark ? const Color(0xFF062E6F) : Colors.white,
      surface: surfaceBg,
      surfaceContainerHighest: semantic.surfaceContainer,
      onSurface: inkPrimary,
      onSurfaceVariant: inkSecondary,
      outlineVariant: hairline,
    );

    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceBg,
      useMaterial3: true,
      extensions: [semantic],
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w500,
          color: inkPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w500,
          color: inkPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: inkPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          height: 1.45,
          color: inkPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          height: 1.45,
          color: inkSecondary,
        ),
        labelLarge: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inspector = LinkInspectorPage(
      validator: widget.validator,
      familySharingService: widget.familySharingService,
      onBypassSplash: () {
        if (!_skipSplashTrigger.value) {
          _skipSplashTrigger.value = true;
        }
      },
    );
    return MaterialApp(
      title: 'LinkSniff',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: widget.showSplash
          ? SplashGate(
              skipTrigger: _skipSplashTrigger,
              child: inspector,
            )
          : inspector,
    );
  }
}

class LinkInspectorPage extends StatefulWidget {
  const LinkInspectorPage({
    super.key,
    this.validator,
    this.familySharingService,
    this.onBypassSplash,
  });

  final DomainValidator? validator;
  final FamilySharingService? familySharingService;
  final VoidCallback? onBypassSplash;

  @override
  State<LinkInspectorPage> createState() => _LinkInspectorPageState();
}

class _LinkInspectorPageState extends State<LinkInspectorPage>
    with WidgetsBindingObserver {
  static const _shareChannel = MethodChannel('linksniff/share');
  static const _tipsChannel = MethodChannel('linksniff/tips');

  late final DomainValidator _validator = widget.validator ?? DomainValidator();
  final _urlController = TextEditingController();
  final _scrollController = ScrollController();
  StreamSubscription<List<SharedMediaFile>>? _mediaSub;

  static const _freeOnlineCheckLimit = 5;
  static const _showTipJar = false;
  static const _enableBreachAlerts = bool.fromEnvironment(
    'ENABLE_BREACH_ALERTS',
    defaultValue: false,
  );
  static const _proPersonalProductId = 'com.app.linksniff.pro.personal';
  static const _proFamilyProductId = 'com.app.linksniff.pro.family';
  static const _forcePro = !kReleaseMode && bool.fromEnvironment('FORCE_PRO');
  static const _forceProPlan = String.fromEnvironment(
    'FORCE_PRO_PLAN',
    defaultValue: 'family',
  );
  static const _monitorTestMode =
      !kReleaseMode && bool.fromEnvironment('MONITOR_TEST_MODE');
  static const _enableAndroidFamilyHosting = bool.fromEnvironment(
    'ENABLE_ANDROID_FAMILY_HOSTING',
    defaultValue: true,
  );

  late final BreachMonitorService _breachMonitorService = _monitorTestMode
      ? HibpTestBreachMonitorService()
      : BreachMonitorService();
  late final FamilySharingService _familySharingService =
      widget.familySharingService ?? HttpFamilySharingService();

  bool _isChecking = false;
  bool _onlineCheckEnabled = true;
  bool _isPro = _forcePro;
  String? _proPlanId = _forcePro
      ? (_forceProPlan.toLowerCase() == 'personal'
          ? _proPersonalProductId
          : _proFamilyProductId)
      : null;
  FamilyState _familyState = FamilyState.empty;

  bool get _isAndroidFamilyMode =>
      Theme.of(context).platform == TargetPlatform.android;
  bool get _effectiveIsPro =>
      _isPro || (_isAndroidFamilyMode && _familyState.isActiveFamily);
  String? get _effectiveProPlanId => _isPro
      ? _proPlanId
      : ((_isAndroidFamilyMode && _familyState.isActiveFamily)
          ? _familyState.planId
          : null);
  bool get _canHostFamily =>
      (_isAndroidFamilyMode && _enableAndroidFamilyHosting) ||
      _familyState.isOwner;
  String? _familyPriceLabel;
  String? _personalPriceLabel;
  final ValueNotifier<({bool isPurchasing, bool isRestoring})>
      _proBusyNotifier =
      ValueNotifier((isPurchasing: false, isRestoring: false));
  bool _shareSheetPinned = false;
  bool _hasUsedShareSheet = false;
  bool _pinBannerDismissed = false;
  bool _breachTipDismissed = false;
  bool _hasClipboardUrlPrompt = false;
  bool _clipboardPromptDismissed = false;
  bool _isOnboardingOpen = false;
  bool _quickVerdictOpen = false;
  bool _tipInProgress = false;
  int _freeOnlineChecksUsed = 0;
  int _activeScanId = 0;
  final _onboardingDemoTrigger = ValueNotifier<int>(0);
  String? _scanningUrl;
  String? _inputError;
  List<({String id, String label, String price})> _tipProducts = const [];
  List<_ScanLogEntry> _scanLogs = const [];
  Set<String> _trustedDomains = <String>{};
  late final Future<void> _trustedDomainsReady = _loadTrustedDomains();
  DomainValidationResult? _result;
  String? _lastHandledUrl;
  DateTime? _lastHandledAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initSharingIntent();
    _loadProStatus();
    _loadFamilyState();
    _loadProProducts();
    _loadTipProducts();
    _loadScanLogs();
    _trustedDomainsReady;
    _checkClipboardForPrompt();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _clipboardPromptDismissed = false;
      _checkClipboardForPrompt();
      _refreshFamilyStateSilently();
    }
  }

  static String _normalizeTrustedDomain(String host) {
    var d = host.trim().toLowerCase();
    while (d.endsWith('.')) {
      d = d.substring(0, d.length - 1);
    }
    if (d.startsWith('www.')) {
      d = d.substring(4);
    }
    return d;
  }

  bool _isTrustedHost(String host) {
    final normalized = _normalizeTrustedDomain(host);
    if (normalized.isEmpty || _trustedDomains.isEmpty) return false;
    for (final trusted in _trustedDomains) {
      if (normalized == trusted || normalized.endsWith('.$trusted')) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadTrustedDomains() async {
    try {
      final raw =
          await _shareChannel.invokeMethod<String>('getTrustedDomains');
      if (!mounted || raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final next = decoded
            .map((e) => _normalizeTrustedDomain(e.toString()))
            .where((e) => e.isNotEmpty)
            .toSet();
        if (!mounted) return;
        setState(() => _trustedDomains = next);
      }
    } catch (_) {}
  }

  Future<void> _saveTrustedDomains(Set<String> domains) async {
    try {
      await _shareChannel.invokeMethod<void>(
        'saveTrustedDomains',
        jsonEncode(domains.toList()..sort()),
      );
    } catch (_) {}
  }

  Future<void> _trustDomain(String rawDomain) async {
    final domain = _normalizeTrustedDomain(rawDomain);
    if (domain.isEmpty) return;
    final next = {..._trustedDomains, domain};
    setState(() => _trustedDomains = next);
    await _saveTrustedDomains(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Added $domain to Trusted Sites — it’ll open right away next time.',
            style: const TextStyle(fontSize: 15),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  Future<void> _untrustDomain(String rawDomain) async {
    final domain = _normalizeTrustedDomain(rawDomain);
    final next = {..._trustedDomains}..remove(domain);
    setState(() => _trustedDomains = next);
    await _saveTrustedDomains(next);
  }

  Future<void> _loadFamilyState() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final stored = await _familySharingService.loadLocalState();
      if (!mounted) return;
      if (stored.isActiveFamily) {
        setState(() => _familyState = stored);
        await _refreshFamilyStateSilently();
      }
    } catch (_) {}
  }

  Future<void> _refreshFamilyStateSilently() async {
    if (defaultTargetPlatform != TargetPlatform.android ||
        !_familyState.isActiveFamily) {
      return;
    }
    try {
      final refreshed = await _familySharingService.refreshStatus(_familyState);
      if (!mounted) return;
      setState(() => _familyState = refreshed);
    } catch (_) {}
  }

  Future<void> _shareFamilyInvite(String formattedCode) async {
    final text =
        'Join my LinkSniff Family plan so you can check suspicious links before you tap.\n\n'
        'Open LinkSniff → Family Sharing and enter this short code:\n'
        '$formattedCode\n\n'
        'Get LinkSniff: $_appShareUrl';
    try {
      await _shareChannel.invokeMethod<void>('shareApp', {'text': text});
    } catch (_) {
      await _copyShareFallback(text);
    }
  }

  void _openFamilySharingSheet() {
    showFamilySharingSheet(
      context,
      service: _familySharingService,
      initialState: _familyState,
      canHostFamily: _canHostFamily,
      onStateChanged: (next) {
        if (!mounted) return;
        setState(() => _familyState = next);
      },
      onShareInvite: _shareFamilyInvite,
      onUpgradeTap: _openPaywall,
    );
  }

  Future<void> _checkClipboardForPrompt() async {
    if (!mounted || _clipboardPromptDismissed) return;
    try {
      final hasUrl =
          await _shareChannel.invokeMethod<bool>('hasClipboardUrl') ?? false;
      if (!mounted) return;
      if (_hasClipboardUrlPrompt != hasUrl) {
        setState(() {
          _hasClipboardUrlPrompt = hasUrl;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadScanLogs() async {
    try {
      final raw = await _shareChannel.invokeMethod<String>('getScanLogs');
      if (!mounted || raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final parsed = decoded
          .map(_ScanLogEntry.fromJson)
          .whereType<_ScanLogEntry>()
          .toList(growable: false);
      setState(() {
        _scanLogs = parsed;
      });
    } catch (_) {}
  }

  Future<void> _saveScanLogs(List<_ScanLogEntry> logs) async {
    try {
      final encoded = jsonEncode(logs.map((e) => e.toJson()).toList());
      await _shareChannel.invokeMethod<void>('saveScanLogs', encoded);
    } catch (_) {}
  }

  void _recordScanLog(DomainValidationResult result) {
    final entry = _ScanLogEntry(
      url: result.finalUrl,
      domain: result.domain,
      riskLevel: result.riskLevel,
      opened: false,
      scannedAt: DateTime.now(),
    );
    final updated = [entry, ..._scanLogs].take(20).toList(growable: false);
    setState(() {
      _scanLogs = updated;
    });
    _saveScanLogs(updated);
  }

  void _markLogOpened(String url) {
    final index = _scanLogs.indexWhere(
      (e) => (e.url == url || e.url == _result?.finalUrl) && !e.opened,
    );
    if (index == -1) return;
    final updated = List<_ScanLogEntry>.from(_scanLogs);
    updated[index] = updated[index].copyWith(opened: true);
    setState(() {
      _scanLogs = updated;
    });
    _saveScanLogs(updated);
  }

  void _clearScanLogs() {
    if (_scanLogs.isEmpty) return;
    final previous = _scanLogs;
    setState(() {
      _scanLogs = const [];
    });
    _saveScanLogs(const []);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Scan logs cleared.',
            style: TextStyle(fontSize: 15),
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              setState(() {
                _scanLogs = previous;
              });
              _saveScanLogs(previous);
            },
          ),
        ),
      );
  }

  Future<void> _loadProStatus() async {
    if (_forcePro) return;
    try {
      final raw = await _tipsChannel.invokeMapMethod<String, dynamic>(
        'getProStatus',
      );
      if (!mounted || raw == null) return;
      _applyProStatus(raw);
    } catch (_) {}
  }

  void _applyProStatus(Map<dynamic, dynamic> raw) {
    if (_forcePro) return;
    final isPro = raw['isPro'] == true;
    final planId = raw['planId']?.toString();
    if (!mounted) return;
    setState(() {
      _isPro = isPro;
      _proPlanId = (planId != null && planId.isNotEmpty) ? planId : null;
    });
  }

  Future<void> _loadProProducts() async {
    try {
      final raw = await _tipsChannel.invokeListMethod<dynamic>(
        'loadProProducts',
      );
      if (!mounted || raw == null) return;
      String? familyPrice;
      String? personalPrice;
      for (final item in raw) {
        if (item is Map) {
          final id = item['id']?.toString() ?? '';
          final price = item['displayPrice']?.toString() ?? '';
          if (price.isEmpty) continue;
          if (id == _proFamilyProductId) {
            familyPrice = '$price/yr';
          } else if (id == _proPersonalProductId) {
            personalPrice = '$price/yr';
          }
        }
      }
      if (familyPrice != null || personalPrice != null) {
        setState(() {
          if (familyPrice != null) _familyPriceLabel = familyPrice;
          if (personalPrice != null) _personalPriceLabel = personalPrice;
        });
      }
    } catch (_) {}
  }

  Future<void> _purchasePro(
    SubscriptionPlan plan,
    BuildContext modalContext,
  ) async {
    if (_proBusyNotifier.value.isPurchasing ||
        _proBusyNotifier.value.isRestoring) {
      return;
    }
    _proBusyNotifier.value = (isPurchasing: true, isRestoring: false);
    final productId = plan == SubscriptionPlan.family
        ? _proFamilyProductId
        : _proPersonalProductId;
    final modalNavigator = Navigator.of(modalContext);
    final modalMessenger = ScaffoldMessenger.maybeOf(modalContext);
    final pageMessenger = ScaffoldMessenger.of(context);

    try {
      final status = await _tipsChannel.invokeMethod<String>(
        'purchasePro',
        {'productId': productId},
      );
      if (!mounted) return;

      if (status == 'purchased') {
        setState(() {
          _isPro = true;
          _proPlanId = productId;
        });
        if (modalNavigator.mounted && modalNavigator.canPop()) {
          modalNavigator.pop();
        }
        pageMessenger.showSnackBar(
          SnackBar(
            content: Text(
              plan == SubscriptionPlan.family
                  ? 'Thank you! Sniffy Family is now active.'
                  : 'Thank you! Sniffy Personal is now active.',
              style: const TextStyle(fontSize: 15),
            ),
          ),
        );
        return;
      }

      final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
      final message = switch (status) {
        'pending' => 'Your purchase is pending approval.',
        'not_found' =>
          'Checkout isn’t live yet — add $productId in App Store Connect to enable purchases.',
        'cancelled' => null,
        'unverified' =>
          'Apple could not verify this purchase right now. Please try again.',
        'unsupported' => isIOS
            ? 'In-app purchases require iOS 15 or newer.'
            : 'In-app purchases are coming soon on Android — enjoy 5 free deep scans every month for now.',
        _ => 'Could not complete purchase right now. Please try again.',
      };
      if (message != null) {
        final messenger = (modalMessenger != null && modalMessenger.mounted)
            ? modalMessenger
            : pageMessenger;
        messenger.showSnackBar(
          SnackBar(
            content: Text(message, style: const TextStyle(fontSize: 15)),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      final messenger = (modalMessenger != null && modalMessenger.mounted)
          ? modalMessenger
          : pageMessenger;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'In-app purchases are currently available on iPhone.',
            style: TextStyle(fontSize: 15),
          ),
        ),
      );
    } finally {
      _proBusyNotifier.value = (isPurchasing: false, isRestoring: false);
    }
  }

  Future<void> _restorePurchases(BuildContext modalContext) async {
    if (_proBusyNotifier.value.isPurchasing ||
        _proBusyNotifier.value.isRestoring) {
      return;
    }
    _proBusyNotifier.value = (isPurchasing: false, isRestoring: true);
    final modalNavigator = Navigator.of(modalContext);
    final modalMessenger = ScaffoldMessenger.maybeOf(modalContext);
    final pageMessenger = ScaffoldMessenger.of(context);

    try {
      final raw = await _tipsChannel.invokeMapMethod<String, dynamic>(
        'restorePurchases',
      );
      if (!mounted) return;
      if (raw != null) {
        _applyProStatus(raw);
      }
      final status = raw?['status']?.toString() ?? 'failed';
      final isPro = raw?['isPro'] == true;

      if (isPro) {
        if (modalNavigator.mounted && modalNavigator.canPop()) {
          modalNavigator.pop();
        }
        pageMessenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Purchases restored — Sniffy Pro is active',
              style: TextStyle(fontSize: 15),
            ),
          ),
        );
        return;
      }

      final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
      final message = switch (status) {
        'none' => 'No active LinkSniff Pro purchase found for this Apple ID.',
        'unsupported' => isIOS
            ? 'Restore Purchases requires iOS 15 or newer.'
            : 'Restore Purchases is coming soon on Android.',
        _ => 'Could not restore purchases right now. Please try again.',
      };
      final messenger = (modalMessenger != null && modalMessenger.mounted)
          ? modalMessenger
          : pageMessenger;
      messenger.showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontSize: 15)),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      final messenger = (modalMessenger != null && modalMessenger.mounted)
          ? modalMessenger
          : pageMessenger;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Restore Purchases is currently available on iPhone.',
            style: TextStyle(fontSize: 15),
          ),
        ),
      );
    } finally {
      _proBusyNotifier.value = (isPurchasing: false, isRestoring: false);
    }
  }

  Future<void> _loadTipProducts() async {
    try {
      final raw = await _tipsChannel.invokeListMethod<dynamic>('loadProducts');
      if (!mounted || raw == null) return;
      final parsed = <({String id, String label, String price})>[];
      for (final item in raw) {
        if (item is Map) {
          final id = item['id']?.toString() ?? '';
          final label = item['displayName']?.toString() ?? '';
          final price = item['displayPrice']?.toString() ?? '';
          if (id.isNotEmpty && price.isNotEmpty) {
            parsed.add((
              id: id,
              label: label.isEmpty ? 'Tip' : label,
              price: price,
            ));
          }
        }
      }
      if (parsed.isNotEmpty) {
        setState(() {
          _tipProducts = parsed;
        });
      }
    } catch (_) {}
  }

  Future<void> _purchaseTip(String productId) async {
    if (_tipInProgress) return;
    setState(() {
      _tipInProgress = true;
    });

    try {
      final status = await _tipsChannel.invokeMethod<String>(
        'purchaseTip',
        {'productId': productId},
      );
      if (!mounted) return;
      final message = switch (status) {
        'purchased' => 'Thank you for supporting LinkSniff',
        'pending' => 'Your tip is pending approval.',
        'not_found' =>
          'Tip Jar is ready — add $productId in App Store Connect (or a StoreKit config in Xcode) to test.',
        'cancelled' => null,
        _ => 'Could not complete tip right now.',
      };
      if (message != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message, style: const TextStyle(fontSize: 15)),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tip Jar is available on iPhone.',
            style: TextStyle(fontSize: 15),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _tipInProgress = false;
        });
      }
    }
  }

  void _initSharingIntent() {
    _shareChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedUrl' && call.arguments is String) {
        _applySharedUrl(call.arguments as String);
      } else if (call.method == 'onQuickAction' && call.arguments is String) {
        _handleQuickAction(call.arguments as String);
      }
    });

    _tipsChannel.setMethodCallHandler((call) async {
      if (call.method == 'onProStatusChanged' && call.arguments is Map) {
        _applyProStatus(call.arguments as Map<dynamic, dynamic>);
      }
    });

    _shareChannel.invokeMethod<bool>('getOnlineCheckEnabled').then((enabled) {
      if (!mounted || enabled == null) return;
      setState(() {
        _onlineCheckEnabled = enabled;
      });
    }).catchError((_) {});

    _shareChannel.invokeMethod<bool>('getShareSheetPinned').then((pinned) {
      if (!mounted || pinned == null) return;
      setState(() {
        _shareSheetPinned = pinned;
      });
    }).catchError((_) {});

    _shareChannel.invokeMethod<bool>('getHasUsedShareSheet').then((used) {
      if (!mounted || used == null) return;
      setState(() {
        _hasUsedShareSheet = used;
      });
    }).catchError((_) {});

    _shareChannel.invokeMethod<bool>('getPinBannerDismissed').then((dismissed) {
      if (!mounted || dismissed == null) return;
      setState(() {
        _pinBannerDismissed = dismissed;
      });
    }).catchError((_) {});

    _shareChannel.invokeMethod<int>('getFreeOnlineChecksUsed').then((used) {
      if (!mounted || used == null) return;
      setState(() {
        _freeOnlineChecksUsed = used;
      });
    }).catchError((_) {});

    _checkInitialLaunchAndOnboarding();

    _mediaSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      _handleSharedFiles,
      onError: (_) {},
    );

    ReceiveSharingIntent.instance.getInitialMedia().then((files) {
      _handleSharedFiles(files);
      ReceiveSharingIntent.instance.reset();
    });
  }

  void _handleQuickAction(String action) {
    widget.onBypassSplash?.call();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (action == 'paste_and_sniff') {
        _pasteAndInspect();
      } else if (action == 'scan_qr') {
        _scanQrCode();
      }
    });
  }

  Future<void> _checkInitialLaunchAndOnboarding() async {
    String? initialQuickAction;
    try {
      initialQuickAction =
          await _shareChannel.invokeMethod<String>('getInitialQuickAction');
    } catch (_) {}

    if (!mounted) return;
    if (initialQuickAction != null && initialQuickAction.trim().isNotEmpty) {
      _handleQuickAction(initialQuickAction.trim());
      return;
    }

    String? initialUrl;
    try {
      initialUrl =
          await _shareChannel.invokeMethod<String>('getInitialSharedUrl');
    } catch (_) {}

    if (!mounted) return;
    if (initialUrl != null && initialUrl.trim().isNotEmpty) {
      _applySharedUrl(initialUrl);
      return;
    }

    var hasSeenOnboarding = true;
    try {
      hasSeenOnboarding =
          await _shareChannel.invokeMethod<bool>('getHasSeenOnboarding') ??
              true;
    } catch (_) {}

    if (!mounted || hasSeenOnboarding || _lastHandledUrl != null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _lastHandledUrl != null) return;

      _shareChannel
          .invokeMethod<void>('setHasSeenOnboarding', true)
          .catchError((_) {});
      _openFirstLaunchOnboarding();
    });
  }

  void _handleSharedFiles(List<SharedMediaFile> files) {
    if (files.isEmpty) return;
    _applySharedUrl(files.first.path);
  }

  void _markShareSheetUsed() {
    if (!_hasUsedShareSheet || !_shareSheetPinned) {
      setState(() {
        _hasUsedShareSheet = true;
        _shareSheetPinned = true;
      });
    }
    _shareChannel
        .invokeMethod<void>('setHasUsedShareSheet', true)
        .catchError((_) {});
    _shareChannel
        .invokeMethod<void>('setShareSheetPinned', true)
        .catchError((_) {});
  }

  void _dismissPinBanner() {
    setState(() {
      _pinBannerDismissed = true;
    });
    _shareChannel
        .invokeMethod<void>('setPinBannerDismissed', true)
        .catchError((_) {});
  }

  void _applySharedUrl(String rawUrl) {
    final shared = rawUrl.trim();
    if (shared.isEmpty) return;

    widget.onBypassSplash?.call();

    final now = DateTime.now();
    if (_lastHandledUrl == shared &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastHandledUrl = shared;
    _lastHandledAt = now;

    final isFirstShare = !_hasUsedShareSheet;
    _markShareSheetUsed();

    final extracted = DomainValidator.extractUrl(shared) ?? shared;
    final isDemoUrl = extracted
        .toLowerCase()
        .contains('linksniff.app/demo-scam-check');
    if (_isOnboardingOpen && isDemoUrl) {
      _onboardingDemoTrigger.value++;
      return;
    }

    if (isFirstShare && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Nice! That’s the fastest way to check any text before tapping.',
              style: TextStyle(fontSize: 15),
            ),
            duration: Duration(seconds: 4),
          ),
        );
    }

    _urlController.text = extracted;
    _inspectUrl(extracted, showQuickVerdict: true);
    _scrollToTop();
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pasteAndInspect() async {
    // Read the clipboard BEFORE unfocusing: on Android 10+ and some iOS states,
    // dropping focus before reading can cause the OS to return null silently.
    var text = '';
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      text = data?.text?.trim() ?? '';
    } catch (_) {}

    if (text.isEmpty) {
      try {
        final nativeText =
            await _shareChannel.invokeMethod<String>('getClipboardText');
        text = nativeText?.trim() ?? '';
      } catch (_) {}
    }

    FocusManager.instance.primaryFocus?.unfocus();

    if (text.isEmpty) {
      final typed = _urlController.text.trim();
      if (typed.isNotEmpty) {
        await _inspectUrl(typed);
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Couldn’t read the clipboard yet. Tap Allow Paste if asked, or long-press the box and tap Paste.',
            style: TextStyle(fontSize: 15),
          ),
        ),
      );
      return;
    }

    final extracted = DomainValidator.extractUrl(text);
    final displayText = extracted ?? text;

    setState(() {
      _urlController.value = TextEditingValue(
        text: displayText,
        selection: TextSelection.collapsed(offset: displayText.length),
      );
    });

    if (extracted != null && extracted != text && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Extracted web link from pasted text.',
            style: TextStyle(fontSize: 15),
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }

    await _inspectUrl(displayText);
  }

  Future<void> _scanQrCode() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const QrScannerPage(),
      ),
    );
    if (!mounted) return;
    final text = scanned?.trim() ?? '';
    if (text.isEmpty) return;
    final extracted = DomainValidator.extractUrl(text) ?? text;
    _urlController.text = extracted;
    await _inspectUrl(extracted, showQuickVerdict: true);
  }

  void _clear() {
    FocusManager.instance.primaryFocus?.unfocus();
    _activeScanId++;
    _urlController.clear();
    setState(() {
      _isChecking = false;
      _scanningUrl = null;
      _inputError = null;
      _result = null;
    });
  }

  void _cancelScan() {
    _activeScanId++;
    setState(() {
      _isChecking = false;
      _scanningUrl = null;
    });
  }

  Future<void> _toggleOnlineCheck() async {
    final nextValue = !_onlineCheckEnabled;
    setState(() {
      _onlineCheckEnabled = nextValue;
    });
    try {
      await _shareChannel.invokeMethod<void>('setOnlineCheckEnabled', nextValue);
    } catch (_) {}

    if (nextValue && !_validator.isOnlineConfigured) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Online lookup service is not configured for this build.',
            style: TextStyle(fontSize: 15),
          ),
        ),
      );
    }

    if (_urlController.text.trim().isNotEmpty) {
      await _inspectUrl(_urlController.text);
    }
  }

  Future<void> _inspectUrl(
    String rawUrl, {
    bool showQuickVerdict = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;

    final extracted = DomainValidator.extractUrl(trimmed);
    if (extracted == null) {
      _activeScanId++;
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
        _result = null;
        _inputError =
            'That doesn’t look like a web link. Try pasting a URL like https://example.com.';
      });
      return;
    }

    if (extracted != trimmed) {
      _urlController.value = TextEditingValue(
        text: extracted,
        selection: TextSelection.collapsed(offset: extracted.length),
      );
    }

    if (extracted.toLowerCase().contains('linksniff.app/demo-scam-check')) {
      _activeScanId++;
      final demoResult = _buildDemoResult();
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
        _inputError = null;
        _result = demoResult;
      });
      _recordScanLog(demoResult);
      return;
    }

    final localResult = _validator.validateLocal(extracted);
    if (localResult.domain.isEmpty) {
      _activeScanId++;
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
        _result = null;
        _inputError =
            'That doesn’t look like a valid HTTP/HTTPS link. Check the address and try again.';
      });
      return;
    }

    if (showQuickVerdict) {
      await _trustedDomainsReady;
      if (!mounted) return;
    }

    if (showQuickVerdict &&
        localResult.riskLevel == RiskLevel.safe &&
        _isTrustedHost(localResult.domain)) {
      _activeScanId++;
      final target = localResult.cleanedUrl ?? localResult.finalUrl;
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
        _inputError = null;
        _result = localResult;
      });
      _recordScanLog(localResult);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Trusted site — opened ${localResult.domain}',
              style: const TextStyle(fontSize: 15),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      await _openCheckedUrl(target);
      return;
    }

    if (!_onlineCheckEnabled) {
      _activeScanId++;
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
        _inputError = null;
        _result = localResult;
      });
      _recordScanLog(localResult);
      if (showQuickVerdict && mounted) {
        _showQuickVerdictSheet(localResult);
      }
      return;
    }

    if (!_effectiveIsPro &&
        Theme.of(context).platform == TargetPlatform.iOS &&
        _freeOnlineChecksUsed >= _freeOnlineCheckLimit) {
      _activeScanId++;
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
      });
      _openPaywall(
        limitNotice:
            "You've used all $_freeOnlineCheckLimit free online checks this month. Upgrade for unlimited checks.",
      );
      return;
    }

    final scanId = ++_activeScanId;
    setState(() {
      _isChecking = true;
      _scanningUrl = extracted;
      _inputError = null;
      _result = null;
    });

    final fullResult = await _validator.validate(
      extracted,
      checkOnline: true,
    );
    if (!mounted || scanId != _activeScanId) return;

    final shouldCountOnlineCheck = !_effectiveIsPro && fullResult.onlineCheckUsed;
    final nextUsed = shouldCountOnlineCheck
        ? _freeOnlineChecksUsed + 1
        : _freeOnlineChecksUsed;
    setState(() {
      _isChecking = false;
      _scanningUrl = null;
      _result = fullResult;
      _freeOnlineChecksUsed = nextUsed;
    });
    if (shouldCountOnlineCheck) {
      _shareChannel
          .invokeMethod<void>('setFreeOnlineChecksUsed', nextUsed)
          .catchError((_) {});
    }
    _recordScanLog(fullResult);
    if (showQuickVerdict && mounted) {
      _showQuickVerdictSheet(fullResult);
    }
  }

  void _showQuickVerdictSheet(DomainValidationResult result) {
    if (_quickVerdictOpen || !mounted) return;
    _quickVerdictOpen = true;
    final launchTarget = result.cleanedUrl ?? result.finalUrl;
    final isSafe = result.riskLevel == RiskLevel.safe;
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final (badgeText, fg, bg, icon) = switch (result.riskLevel) {
      RiskLevel.safe => (
          'No red flags spotted',
          appColors.safeFg,
          appColors.safeBg,
          Icons.verified_user_rounded,
        ),
      RiskLevel.caution => (
          'Use caution',
          appColors.cautionFg,
          appColors.cautionBg,
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'Sniffy caught a scam',
          appColors.highFg,
          appColors.highBg,
          Icons.gpp_bad_rounded,
        ),
    };
    final topWarnings = result.warnings.take(2).toList();
    final caughtEarly = !isSafe && !result.webRiskFlagged;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(icon, color: fg, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          result.onlineCheckUsed
                              ? 'Checked online & on-device'
                              : 'Local check only — stay cautious',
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
            if (caughtEarly) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: appColors.tipBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bolt_rounded,
                        size: 18, color: appColors.tipAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Caught before browser blocklists',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              result.domain.isNotEmpty ? result.domain : launchTarget,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              launchTarget,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (topWarnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...topWarnings.map(
                (w) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, size: 17, color: fg),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          w,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (isSafe)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _openCheckedUrl(launchTarget);
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text(
                  'Open website',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(sheetContext).pop(),
                icon: const Icon(Icons.shield_outlined, size: 18),
                label: const Text(
                  'Close & stay safe',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
            const SizedBox(height: 8),
            if (!isSafe) ...[
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _askFamilyAboutResult(result);
                },
                icon: const Icon(Icons.family_restroom_rounded, size: 18),
                label: const Text(
                  'Ask family (“Is this safe?”)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _openCheckedUrl(launchTarget);
                },
                child: Text(
                  'Open website anyway',
                  style: TextStyle(
                    fontSize: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ] else ...[
              if (result.domain.isNotEmpty)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isTrustedHost(result.domain)
                      ? null
                      : () {
                          Navigator.of(sheetContext).pop();
                          _trustDomain(result.domain);
                        },
                  icon: Icon(
                    _isTrustedHost(result.domain)
                        ? Icons.verified_rounded
                        : Icons.bookmark_add_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _isTrustedHost(result.domain)
                        ? 'Trusted site ✓'
                        : 'Always trust ${result.domain}',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Done'),
              ),
            ],
          ],
        ),
      ),
    ).whenComplete(() {
      _quickVerdictOpen = false;
    });
  }

  Future<void> _openCheckedUrl(String url) async {
    _markLogOpened(url);
    await _openFinalUrl(url);
  }

  Future<void> _openFinalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return;
    }
    if (Theme.of(context).platform == TargetPlatform.android) {
      try {
        final opened = await _shareChannel.invokeMethod<bool>(
          'openExternalBrowser',
          {'url': url},
        );
        if (opened == true) return;
      } catch (_) {}
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _sendBetaFeedback() async {
    final platform = Theme.of(context).platform == TargetPlatform.iOS
        ? 'iOS'
        : 'Android';
    final encodedQuery = {
      'subject': 'LinkSniff Beta Feedback ($platform)',
      'body':
          'Platform: $platform\nVersion: 1.0.0\n\nWhat happened or what could be better?\n',
    }
        .entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    final uri = Uri.parse('mailto:support@linksniff.app?$encodedQuery');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Email us anytime at support@linksniff.app'),
          ),
        );
    }
  }

  Future<void> _setShareSheetPinned(bool pinned) async {
    setState(() {
      _shareSheetPinned = pinned;
    });
    try {
      await _shareChannel.invokeMethod<void>('setShareSheetPinned', pinned);
    } catch (_) {}
  }

  void _openOnboarding() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShareSheetOnboardingPage(
          isPinned: _shareSheetPinned,
          hasUsedShareSheet: _hasUsedShareSheet,
          onMarkPinned: () => _setShareSheetPinned(true),
        ),
      ),
    );
  }

  DomainValidationResult _buildDemoResult() {
    return DomainValidationResult(
      originalUrl: OnboardingFlowPage.demoScamCheckUrl,
      finalUrl: 'https://auspost-parcel-redelivery.example',
      domain: 'auspost-parcel-redelivery.example',
      registrableDomain: 'auspost-parcel-redelivery.example',
      riskLevel: RiskLevel.high,
      warnings: const [
        'Simulated Australia Post parcel redelivery scam pattern.',
        'Brand impersonation on an unofficial domain.',
        'Registered just 2 days ago (simulated demo check).',
      ],
      redirectChain: const [
        OnboardingFlowPage.demoScamCheckUrl,
        'https://auspost-parcel-redelivery.example',
      ],
      onlineCheckUsed: true,
      onlineCheckRequested: true,
      certificateValid: false,
      urlhausChecked: true,
      structureIssuesFound: true,
      domainRegisteredAt: DateTime.now().subtract(const Duration(days: 2)),
      aiExplanation:
          'This is a safe simulated AusPost scam link so you can see how Sniffy flags dangerous links before you tap.',
    );
  }

  void _openFirstLaunchOnboarding() {
    _isOnboardingOpen = true;
    final demoResult = _buildDemoResult();
    Navigator.of(context)
        .push(
      MaterialPageRoute<void>(
        builder: (onboardingContext) =>
            ValueListenableBuilder<({bool isPurchasing, bool isRestoring})>(
          valueListenable: _proBusyNotifier,
          builder: (_, busy, _) => OnboardingFlowPage(
            demoScanTrigger: _onboardingDemoTrigger,
            familyPriceLabel: _familyPriceLabel,
            personalPriceLabel: _personalPriceLabel,
            showBreachAlerts: _enableBreachAlerts,
            isPurchasing: busy.isPurchasing,
            isRestoring: busy.isRestoring,
            demoScanningCardBuilder: (_) => const _ScanningStatusCard(
              url: OnboardingFlowPage.demoScamCheckUrl,
            ),
            demoResultCardBuilder: (_) => _ResultCard(
              result: demoResult,
              isDemo: true,
              onOpen: (_) async {},
              onShare: () {},
            ),
            onContinueFree: () => Navigator.of(onboardingContext).pop(),
            onRestorePurchases: () => _restorePurchases(onboardingContext),
            onSkippedPin: () {
              if (!mounted) return;
              setState(() {
                _pinBannerDismissed = false;
              });
            },
            onShareSheetCompleted: _markShareSheetUsed,
            onOpenShareSheetToPin: (demoUrl) async {
              try {
                final completed = await _shareChannel.invokeMethod<bool>(
                  'openShareSheetGuide',
                  {'url': demoUrl},
                );
                return completed ?? false;
              } catch (_) {
                return false;
              }
            },
            onStartTrial: (plan) => _purchasePro(plan, onboardingContext),
          ),
        ),
      ),
    )
        .whenComplete(() {
      _isOnboardingOpen = false;
    });
  }

  void _openPaywall({String? limitNotice}) {
    if (Theme.of(context).platform != TargetPlatform.iOS) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Subscriptions are coming soon on Android — enjoy LinkSniff free for now.',
            style: TextStyle(fontSize: 15),
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (paywallContext) =>
            ValueListenableBuilder<({bool isPurchasing, bool isRestoring})>(
          valueListenable: _proBusyNotifier,
          builder: (_, busy, _) => PaywallScreen(
            limitNotice: limitNotice,
            familyPriceLabel: _familyPriceLabel,
            personalPriceLabel: _personalPriceLabel,
            showBreachAlerts: _enableBreachAlerts,
            isPurchasing: busy.isPurchasing,
            isRestoring: busy.isRestoring,
            onContinueFree: () => Navigator.of(paywallContext).pop(),
            onRestorePurchases: () => _restorePurchases(paywallContext),
            onStartTrial: (plan) => _purchasePro(plan, paywallContext),
          ),
        ),
      ),
    );
  }

  void _inspectFromHistory(_ScanLogEntry entry) {
    _urlController.value = TextEditingValue(
      text: entry.url,
      selection: TextSelection.collapsed(offset: entry.url.length),
    );
    _scrollToTop();
    _inspectUrl(entry.url);
  }

  void _openSafetyCheckupSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.48,
          maxChildSize: 0.94,
          builder: (_, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    child: _BreachToolsCard(
                      checkedUrl: _result?.finalUrl,
                      isPro: _effectiveIsPro,
                      showBreachAlerts: _enableBreachAlerts,
                      inSheet: true,
                      maxMonitoredItems:
                          _effectiveProPlanId == _proFamilyProductId
                              ? 5
                              : (_effectiveIsPro ? 1 : 0),
                      planLabel: _effectiveProPlanId == _proFamilyProductId
                          ? 'Sniffy Family'
                          : (_effectiveIsPro ? 'Sniffy Personal' : 'Free'),
                      isTestMode: _monitorTestMode,
                      breachMonitorService: _breachMonitorService,
                      onUpgradeTap: () {
                        Navigator.of(sheetContext).pop();
                        _openPaywall();
                      },
                      onOpenUrl: _openFinalUrl,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openAllLogsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.9,
          builder: (_, scrollController) {
            return _ScanLogsSheetContent(
              logs: _scanLogs,
              scrollController: scrollController,
              onSelectLog: (entry) {
                Navigator.of(sheetContext).pop();
                _inspectFromHistory(entry);
              },
              onClear: () {
                Navigator.of(sheetContext).pop();
                _clearScanLogs();
              },
            );
          },
        );
      },
    );
  }

  static const _appShareUrl = String.fromEnvironment(
    'APP_SHARE_URL',
    defaultValue: 'https://linksniff.app',
  );

  Future<void> _shareApp() async {
    try {
      await _shareChannel.invokeMethod<void>('shareApp', {'url': _appShareUrl});
    } catch (_) {
      await _copyShareFallback(
        'Sniff out phishy links before you tap — keep yourself and your friends safe with LinkSniff. $_appShareUrl',
      );
    }
  }

  String _buildResultShareText(DomainValidationResult result) {
    final targetUrl = result.cleanedUrl ?? result.finalUrl;
    final hostLabel =
        result.domain.isNotEmpty ? result.domain : result.finalUrl;

    return switch (result.riskLevel) {
      RiskLevel.safe =>
        'Sniffy checked this link with LinkSniff and spotted no red flags:\n$targetUrl\n\nCheck links before you tap: $_appShareUrl',
      RiskLevel.caution =>
        'Heads up — Sniffy checked $hostLabel with LinkSniff and noticed some caution signs:\n$targetUrl\n\nCheck links before you tap: $_appShareUrl',
      RiskLevel.high =>
        'Careful! Sniffy caught a scam on $hostLabel with LinkSniff'
            '${result.warnings.isNotEmpty ? ' (${result.warnings.first})' : ''}.\n\nCheck links before you tap: $_appShareUrl',
    };
  }

  Future<void> _shareResult(DomainValidationResult result) async {
    final text = _buildResultShareText(result);
    try {
      await _shareChannel.invokeMethod<void>('shareApp', {'text': text});
    } catch (_) {
      await _copyShareFallback(text);
    }
  }

  Future<void> _askFamilyAboutResult(DomainValidationResult result) async {
    final hostLabel =
        result.domain.isNotEmpty ? result.domain : result.finalUrl;
    final topWarning =
        result.warnings.isNotEmpty ? '\nWarning sign: ${result.warnings.first}' : '';
    final verdict = result.riskLevel == RiskLevel.high
        ? 'Sniffy flagged this as a likely scam'
        : 'Sniffy noticed some caution signs';
    final text =
        'Hey — is this link safe? $verdict ($hostLabel).$topWarning\n\nChecked with LinkSniff: $_appShareUrl';
    try {
      await _shareChannel.invokeMethod<void>('shareApp', {'text': text});
    } catch (_) {
      await _copyShareFallback(text);
    }
  }

  Future<void> _copyShareFallback(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Copied share message — paste it to send to a friend.',
          style: TextStyle(fontSize: 15),
        ),
      ),
    );
  }

  void _showHowItWorksSheet(BuildContext context) {
    final steps = [
      (
        number: '1',
        title: 'Spots tricks',
        description:
            'Flags fake brand names, look-alikes, and hidden redirects.',
        icon: Icons.spellcheck_rounded,
      ),
      (
        number: '2',
        title: 'Cleans & checks HTTPS',
        description:
            'Follows short links, removes tracking tags, and verifies the lock.',
        icon: Icons.lock_outline_rounded,
      ),
      (
        number: '3',
        title: 'Optional online scan',
        description:
            'When on, checks Web Risk, URLhaus, and domain age.',
        icon: Icons.cloud_done_outlined,
      ),
      (
        number: '4',
        title: 'You decide',
        description:
            'Shows the real site first and warns before opening risky links.',
        icon: Icons.verified_user_outlined,
      ),
    ];

    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.62,
          minChildSize: 0.45,
          maxChildSize: 0.85,
          builder: (_, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: colorScheme.primary,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'How LinkSniff works',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'LinkSniff checks links before you tap them.',
                  style: TextStyle(
                    fontSize: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: appColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            steps[i].number,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onPrimary,
                            ),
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
                                      steps[i].title,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    steps[i].icon,
                                    size: 18,
                                    color: colorScheme.primary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                steps[i].description,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.35,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: appColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.privacy_tip_outlined,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Checks only the link you pick — never runs in the background or slows your phone. With Online Safety Check off, links stay on your device. When on, links are checked via Google Web Risk, URLhaus, and RDAP. LinkSniff spots common warning signs, but always stay cautious with unexpected messages.',
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.4,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _effectiveIsPro ? appColors.safeBg : appColors.tipBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _effectiveIsPro
                                ? Icons.verified_rounded
                                : Icons.workspace_premium_outlined,
                            size: 20,
                            color: _effectiveIsPro
                                ? appColors.safeFg
                                : appColors.tipAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _familyState.isMember
                                  ? 'Sniffy Family Active — Shared (${_familyState.memberCount}/${_familyState.maxMembers})'
                                  : _familyState.isOwner
                                      ? 'Sniffy Family Owner — ${_familyState.memberCount}/${_familyState.maxMembers} members'
                                      : Theme.of(context).platform !=
                                              TargetPlatform.iOS
                                          ? 'LinkSniff Android — Free Launch & Family Beta'
                                          : (_effectiveIsPro
                                              ? (_effectiveProPlanId ==
                                                      _proFamilyProductId
                                                  ? 'Sniffy Family Active — Up to 5 members'
                                                  : 'Sniffy Personal Active — 1 person')
                                              : 'Free Plan ($_freeOnlineChecksUsed/$_freeOnlineCheckLimit deep scans used)'),
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Theme.of(context).platform == TargetPlatform.iOS &&
                                _proPlanId == _proFamilyProductId
                            ? 'Shared automatically with your Apple Family Sharing group. No VPN · No SMS reading · No account required.'
                            : 'No VPN · No SMS reading · No account required.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (Theme.of(context).platform ==
                              TargetPlatform.android)
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                _openFamilySharingSheet();
                              },
                              icon: const Icon(Icons.family_restroom_rounded,
                                  size: 18),
                              label: Text(
                                _familyState.isActiveFamily
                                    ? 'Manage family'
                                    : 'Family sharing',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          if (!_effectiveIsPro &&
                              Theme.of(context).platform == TargetPlatform.iOS)
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                _openPaywall();
                              },
                              child: const Text(
                                'Upgrade to Pro',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          if (Theme.of(context).platform == TargetPlatform.iOS)
                            TextButton(
                              onPressed: () => _restorePurchases(sheetContext),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Restore Purchases',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_trustedDomains.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: appColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bolt_rounded,
                                size: 18, color: colorScheme.primary),
                            const SizedBox(width: 6),
                            Text(
                              'Trusted sites (Fast Pass)',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: (_trustedDomains.toList()..sort())
                              .map(
                                (domain) => InputChip(
                                  label: Text(domain),
                                  onDeleted: () {
                                    _untrustDomain(domain);
                                    Navigator.of(sheetContext).pop();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Removed $domain from Trusted Sites.',
                                          style: const TextStyle(fontSize: 15),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Material(
                  color: appColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _openOnboarding();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            Theme.of(context).platform == TargetPlatform.iOS
                                ? Icons.ios_share_rounded
                                : Icons.share_rounded,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Share Sheet Pin Guide',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                Text(
                                  _shareSheetPinned
                                      ? 'Marked as pinned · tap to view guide again'
                                      : 'Quick 3-step setup to check links faster',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Designed by a human for family safety, and coded with help from Gemini & Antigravity.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Got it', style: TextStyle(fontSize: 15)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mediaSub?.cancel();
    _onboardingDemoTrigger.dispose();
    _proBusyNotifier.dispose();
    _urlController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final hasInput = _urlController.text.trim().isNotEmpty;
    final showGreeting =
        _result == null && !_isChecking && _inputError == null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icon/linksniff_icon.png',
                width: 28,
                height: 28,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'LinkSniff',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
            ),
            if (_effectiveIsPro) ...[
              const SizedBox(width: 8),
              const _ProBadge(),
            ],
          ],
        ),
        actions: [
          if (_result != null || hasInput || _isChecking || _inputError != null)
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _clear,
              child: const Text('New check', style: TextStyle(fontSize: 15)),
            ),
          IconButton(
            tooltip: 'How it works',
            onPressed: () => _showHowItWorksSheet(context),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          IconButton(
            tooltip: 'Share LinkSniff',
            onPressed: _shareApp,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: SafeArea(
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              if (isIOS &&
                  _scanLogs.isNotEmpty &&
                  !_hasUsedShareSheet &&
                  !_shareSheetPinned &&
                  !_pinBannerDismissed) ...[
                _PinSniffyTopBanner(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ShareSheetOnboardingPage(
                          isPinned: _shareSheetPinned,
                          hasUsedShareSheet: _hasUsedShareSheet,
                          autoOpenOnLaunch: true,
                          onMarkPinned: () => _setShareSheetPinned(true),
                        ),
                      ),
                    );
                  },
                  onDismiss: _dismissPinBanner,
                ),
                const SizedBox(height: 12),
              ],
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: showGreeting
                    ? const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(height: 6),
                          _GeminiGreetingHeader(),
                          SizedBox(height: 14),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              if (_hasClipboardUrlPrompt &&
                  !_clipboardPromptDismissed &&
                  !_isChecking &&
                  _result == null) ...[
                _CopiedLinkPromptCard(
                  onCheck: () {
                    setState(() {
                      _hasClipboardUrlPrompt = false;
                      _clipboardPromptDismissed = true;
                    });
                    _pasteAndInspect();
                  },
                  onDismiss: () {
                    setState(() {
                      _hasClipboardUrlPrompt = false;
                      _clipboardPromptDismissed = true;
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
              _GeminiPromptComposer(
                controller: _urlController,
                isChecking: _isChecking,
                hasText: hasInput,
                showQrButton: true,
                onChanged: () {
                  final raw = _urlController.text;
                  // If the user long-press pasted an entire SMS/email containing a link,
                  // pull out just the URL right away so it matches the demo experience.
                  if (raw.contains(RegExp(r'\s'))) {
                    final extracted = DomainValidator.extractUrl(raw);
                    if (extracted != null && extracted != raw.trim()) {
                      _urlController.value = TextEditingValue(
                        text: extracted,
                        selection:
                            TextSelection.collapsed(offset: extracted.length),
                      );
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Sniffy pulled the web link from your message.',
                              style: TextStyle(fontSize: 15),
                            ),
                            duration: Duration(seconds: 2),
                          ),
                        );
                    }
                  }
                  setState(() {
                    _inputError = null;
                  });
                },
                onSubmit: () => _inspectUrl(_urlController.text),
                onPaste: _pasteAndInspect,
                onScanQr: _scanQrCode,
                onClear: _clear,
              ),
              if (!hasInput && !_isChecking && _result == null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    avatar: Icon(
                      Icons.play_circle_outline_rounded,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    label: const Text(
                      'Try a sample AusPost scam',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    side: BorderSide(color: colorScheme.outlineVariant),
                    backgroundColor: context.appColors.cardSurface,
                    onPressed: () {
                      _urlController.text = OnboardingFlowPage.demoScamCheckUrl;
                      _inspectUrl(OnboardingFlowPage.demoScamCheckUrl);
                    },
                  ),
                ),
              ],
              if (_inputError != null) ...[
                const SizedBox(height: 10),
                _InlineErrorBanner(message: _inputError!),
              ],
              const SizedBox(height: 12),
              _OnlineCheckToggleCard(
                enabled: _onlineCheckEnabled,
                isChecking: _isChecking,
                isPro: _effectiveIsPro,
                showUpgrade: isIOS,
                freeChecksRemaining:
                    (_freeOnlineCheckLimit - _freeOnlineChecksUsed)
                        .clamp(0, _freeOnlineCheckLimit),
                freeCheckLimit: _freeOnlineCheckLimit,
                onToggle: _toggleOnlineCheck,
                onUpgrade: () => _openPaywall(
                  limitNotice: _freeOnlineChecksUsed >= _freeOnlineCheckLimit
                      ? "You've used all $_freeOnlineCheckLimit free online checks this month. Upgrade for unlimited checks."
                      : null,
                ),
              ),
              if (_scanLogs.isNotEmpty && _result == null && !_isChecking) ...[
                const SizedBox(height: 10),
                _ProtectionStatsPill(logs: _scanLogs),
              ],
              if (_scanLogs.length >= 2 &&
                  _result == null &&
                  !_isChecking &&
                  !_breachTipDismissed) ...[
                const SizedBox(height: 10),
                _BreachDiscoveryTipCard(
                  onTap: _openSafetyCheckupSheet,
                  onDismiss: () => setState(() => _breachTipDismissed = true),
                ),
              ],
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: _isChecking
                    ? Padding(
                        key: const ValueKey('scanning'),
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _ScanningStatusCard(
                          url: _scanningUrl ?? _urlController.text.trim(),
                          onCancel: _cancelScan,
                        ),
                      )
                    : _result != null
                        ? Padding(
                            key: ValueKey('result_${_result!.finalUrl}_${_result!.onlineCheckUsed}'),
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _ResultCard(
                              result: _result!,
                              onOpen: _openCheckedUrl,
                              onShare: () => _shareResult(_result!),
                              onAskFamily: () => _askFamilyAboutResult(_result!),
                              onCheckPasswordLeak: () =>
                                  showPasswordLeakCheckSheet(
                                context,
                                onOpenExternal: () => _openFinalUrl(
                                  'https://haveibeenpwned.com/Passwords',
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
              ),
              _ShareSheetGuideCard(
                isIOS: isIOS,
                isPinned: _shareSheetPinned,
                onOpenGuide: _openOnboarding,
                onTogglePinned: () =>
                    _setShareSheetPinned(!_shareSheetPinned),
              ),
              const SizedBox(height: 12),
              _QuickToolsRow(
                showFamily: !isIOS,
                familyActive: _familyState.isActiveFamily,
                historyCount: _scanLogs.length,
                onSafetyTap: _openSafetyCheckupSheet,
                onHistoryTap: _openAllLogsSheet,
                onFamilyTap: _openFamilySharingSheet,
              ),
              const SizedBox(height: 12),
              _FirstAidCard(onOpenUrl: _openFinalUrl),
              if (_showTipJar && isIOS) ...[
                const SizedBox(height: 16),
                _TipJarCard(
                  products: _tipProducts,
                  isBusy: _tipInProgress,
                  onSelectTip: _purchaseTip,
                ),
              ],
              const SizedBox(height: 14),
              Center(
                child: TextButton.icon(
                  onPressed: _sendBetaFeedback,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                  label: Text(
                    'Send beta feedback',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'No VPN · No SMS reading · No account required',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Human-made · Built with Gemini & Antigravity',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GeminiGreetingHeader extends StatelessWidget {
  const _GeminiGreetingHeader();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sniff out phishy links',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w500,
            color: colorScheme.onSurface,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Paste, scan a QR code, or share straight from any message or browser.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _InlineErrorBanner extends StatelessWidget {
  const _InlineErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: appColors.cautionBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: appColors.cautionFg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.35,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanningStatusCard extends StatelessWidget {
  const _ScanningStatusCard({
    required this.url,
    this.onCancel,
  });

  final String url;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: appColors.cardSurface,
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
                  'Sniffy is checking this link...',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              if (onCancel != null)
                TextButton(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  child: const Text('Cancel'),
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
            url,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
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

class _CopiedLinkPromptCard extends StatelessWidget {
  const _CopiedLinkPromptCard({
    required this.onCheck,
    required this.onDismiss,
  });

  final VoidCallback onCheck;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: appColors.tipBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.content_paste_search_rounded,
            size: 24,
            color: appColors.tipAccent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You copied a link',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Tap once and Sniffy will check it safely.',
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onCheck,
            child: const Text(
              'Check',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss copied link prompt',
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _PinSniffyTopBanner extends StatelessWidget {
  const _PinSniffyTopBanner({
    required this.onTap,
    required this.onDismiss,
  });

  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Material(
      color: appColors.tipBg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
          child: Row(
            children: [
              Icon(
                Icons.push_pin_rounded,
                size: 16,
                color: appColors.tipAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tip: Pin Sniffy to your Share Sheet for 1-tap checks →',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss tip',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                onPressed: onDismiss,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShareSheetGuideCard extends StatelessWidget {
  const _ShareSheetGuideCard({
    required this.isIOS,
    required this.isPinned,
    required this.onOpenGuide,
    required this.onTogglePinned,
  });

  final bool isIOS;
  final bool isPinned;
  final VoidCallback onOpenGuide;
  final VoidCallback onTogglePinned;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    if (!isIOS) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: appColors.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: appColors.cardSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.share_rounded,
                color: colorScheme.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Share links straight to LinkSniff',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap Share in any message or browser and pick LinkSniff.',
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
      );
    }

    if (isPinned) {
      return Material(
        color: appColors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onOpenGuide,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: appColors.safeFg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pinned to Share Sheet',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  'View guide',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: appColors.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onOpenGuide,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: appColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.star_outline_rounded,
                  color: colorScheme.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pin LinkSniff to Share Sheet',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Quick 3-step guide for Safari & SMS',
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(44, 44),
                ),
                onPressed: onTogglePinned,
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GeminiPromptComposer extends StatelessWidget {
  const _GeminiPromptComposer({
    required this.controller,
    required this.isChecking,
    required this.hasText,
    required this.showQrButton,
    required this.onChanged,
    required this.onSubmit,
    required this.onPaste,
    required this.onScanQr,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool isChecking;
  final bool hasText;
  final bool showQrButton;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;
  final VoidCallback onPaste;
  final VoidCallback onScanQr;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
      decoration: BoxDecoration(
        color: appColors.surfaceContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            style: TextStyle(fontSize: 18, color: colorScheme.onSurface),
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Paste or type a website link...',
              hintStyle: TextStyle(
                fontSize: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              suffixIcon: hasText
                  ? IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close_rounded, size: 22),
                      onPressed: onClear,
                    )
                  : null,
            ),
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => onSubmit(),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: appColors.cardSurface,
                          foregroundColor: colorScheme.onSurface,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: isChecking ? null : onPaste,
                        icon: const Icon(Icons.content_paste_rounded, size: 18),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Paste & Check',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (showQrButton) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: appColors.cardSurface,
                            foregroundColor: colorScheme.onSurface,
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: isChecking ? null : onScanQr,
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 18,
                          ),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Scan QR',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Ask Sniffy',
                style: IconButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  disabledBackgroundColor: colorScheme.outlineVariant,
                  disabledForegroundColor: colorScheme.onSurfaceVariant,
                  minimumSize: const Size(46, 46),
                ),
                onPressed: isChecking || !hasText ? null : onSubmit,
                icon: const Icon(Icons.arrow_upward_rounded, size: 22),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OnlineCheckToggleCard extends StatelessWidget {
  const _OnlineCheckToggleCard({
    required this.enabled,
    required this.isChecking,
    required this.isPro,
    this.showUpgrade = true,
    required this.freeChecksRemaining,
    required this.freeCheckLimit,
    required this.onToggle,
    required this.onUpgrade,
  });

  final bool enabled;
  final bool isChecking;
  final bool isPro;
  final bool showUpgrade;
  final int freeChecksRemaining;
  final int freeCheckLimit;
  final VoidCallback onToggle;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final limitReached = !isPro && freeChecksRemaining <= 0;
    final accentColor = enabled ? appColors.safeFg : colorScheme.onSurfaceVariant;
    final bgColor = enabled ? appColors.safeBg : appColors.surfaceContainer;

    final subtitle = isPro
        ? (enabled
            ? 'Unlimited deep scans active • No VPN'
            : 'Paused — on-device check only')
        : (enabled
            ? (limitReached
                ? 'Free scans used ($freeCheckLimit/$freeCheckLimit this month) — tap to unlock unlimited'
                : 'Checks scam lists & hidden links • $freeChecksRemaining of $freeCheckLimit free left this month')
            : (limitReached
                ? 'On-device check only • $freeCheckLimit/$freeCheckLimit free deep scans used'
                : 'On-device check only • $freeChecksRemaining of $freeCheckLimit free deep scans left'));

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: isChecking ? null : (enabled && limitReached ? onUpgrade : onToggle),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: appColors.cardSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  enabled ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                  color: accentColor,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            'Online Safety Check',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (isPro) ...[
                          const SizedBox(width: 8),
                          _ProBadge(muted: !enabled),
                        ] else if (showUpgrade) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: isChecking ? null : onUpgrade,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: appColors.cardSurface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: colorScheme.primary
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                'Upgrade',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  height: 1.0,
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: enabled,
                onChanged: isChecking ? null : (_) => onToggle(),
                activeThumbColor: appColors.cardSurface,
                activeTrackColor: appColors.safeFg,
                inactiveThumbColor: colorScheme.onSurfaceVariant,
                inactiveTrackColor: colorScheme.outlineVariant,
                trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProtectionStatsPill extends StatelessWidget {
  const _ProtectionStatsPill({required this.logs});

  final List<_ScanLogEntry> logs;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final riskyCount =
        logs.where((entry) => entry.riskLevel != RiskLevel.safe).length;
    final linkWord = logs.length == 1 ? 'link' : 'links';
    final message = riskyCount > 0
        ? 'Sniffy checked ${logs.length} $linkWord · flagged $riskyCount risky ${riskyCount == 1 ? 'site' : 'sites'}'
        : 'Sniffy checked ${logs.length} $linkWord · all clear so far';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: riskyCount > 0 ? appColors.cautionBg : appColors.safeBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            riskyCount > 0
                ? Icons.shield_outlined
                : Icons.verified_user_outlined,
            size: 16,
            color: riskyCount > 0 ? appColors.cautionFg : appColors.safeFg,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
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

class _ResultCard extends StatefulWidget {
  const _ResultCard({
    required this.result,
    required this.onOpen,
    required this.onShare,
    this.onAskFamily,
    this.onCheckPasswordLeak,
    this.isDemo = false,
  });

  final DomainValidationResult result;
  final Future<void> Function(String url) onOpen;
  final VoidCallback onShare;
  final VoidCallback? onAskFamily;
  final VoidCallback? onCheckPasswordLeak;
  final bool isDemo;

  @override
  State<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<_ResultCard> {
  bool _redirectsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    final (label, color, bgColor, icon) = switch (result.riskLevel) {
      RiskLevel.safe => (
          'No red flags spotted',
          appColors.safeFg,
          appColors.safeBg,
          Icons.verified_user_rounded,
        ),
      RiskLevel.caution => (
          'Sniffy says: Use caution',
          appColors.cautionFg,
          appColors.cautionBg,
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'Sniffy caught a scam',
          appColors.highFg,
          appColors.highBg,
          Icons.gpp_bad_rounded,
        ),
    };

    final (scanTitle, scanDotColor, scanBg) = result.onlineCheckUsed
        ? ('Deep Scan • Online & Local', appColors.safeFg, appColors.safeBg)
        : result.onlineCheckRequested
            ? (
                'Partial Scan • Online Check Unavailable',
                appColors.cautionFg,
                appColors.cautionBg,
              )
            : (
                'Local Check • On-Device Only',
                colorScheme.onSurfaceVariant,
                appColors.surfaceContainer,
              );

    final launchTarget = result.cleanedUrl ?? result.finalUrl;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: appColors.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            label: 'Scan verdict: $label',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Icon(icon, color: color, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                  if (!widget.isDemo)
                    IconButton(
                      tooltip: 'Share result with a friend',
                      style: IconButton.styleFrom(
                        backgroundColor: appColors.cardSurface.withValues(alpha: 0.7),
                        foregroundColor: color,
                      ),
                      onPressed: widget.onShare,
                      icon: const Icon(Icons.ios_share_rounded, size: 20),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scanBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scanDotColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        scanTitle,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: result.onlineCheckUsed
                              ? appColors.safeFg
                              : result.onlineCheckRequested
                                  ? appColors.cautionFg
                                  : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!widget.isDemo) ...[
                  const SizedBox(height: 10),
                  _CheckStatusRow(
                    icon: result.structureIssuesFound
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_rounded,
                    iconColor: result.structureIssuesFound
                        ? (result.riskLevel == RiskLevel.high
                            ? appColors.highFg
                            : appColors.cautionFg)
                        : appColors.safeFg,
                    text: result.structureIssuesFound
                        ? (result.onlineCheckRequested
                            ? 'Structure, lookalikes & redirects: Issues found'
                            : 'Structure & lookalikes: Issues found')
                        : (result.onlineCheckRequested
                            ? 'Structure, lookalikes & redirects: No issues found'
                            : 'Structure & lookalikes: No issues found'),
                    isActive: true,
                  ),
                  if (!result.onlineCheckRequested) ...[
                    const SizedBox(height: 6),
                    _CheckStatusRow(
                      icon: Icons.cloud_off_rounded,
                      iconColor: colorScheme.onSurfaceVariant,
                      text: 'Redirects: Not followed (offline)',
                      isActive: false,
                    ),
                  ],
                  const SizedBox(height: 6),
                  _CertificateStatusRow(
                    certificateValid: result.certificateValid,
                    isHttps: result.finalUrl.startsWith('https://'),
                  ),
                  const SizedBox(height: 6),
                  _CheckStatusRow(
                    icon: result.onlineCheckUsed
                        ? Icons.verified_rounded
                        : Icons.cloud_off_rounded,
                    iconColor: result.onlineCheckUsed
                        ? appColors.safeFg
                        : colorScheme.onSurfaceVariant,
                    text: result.onlineCheckUsed
                        ? 'Google Web Risk (scams & phishing): Verified'
                        : result.onlineCheckRequested
                            ? 'Google Web Risk (scams & phishing): Unavailable'
                            : 'Google Web Risk (scams & phishing): Not checked (offline)',
                    isActive: result.onlineCheckUsed,
                  ),
                  const SizedBox(height: 6),
                  _CheckStatusRow(
                    icon: result.urlhausChecked
                        ? Icons.verified_rounded
                        : Icons.cloud_off_rounded,
                    iconColor: result.urlhausChecked
                        ? appColors.safeFg
                        : colorScheme.onSurfaceVariant,
                    text: result.urlhausChecked
                        ? 'URLhaus (malicious downloads): Verified'
                        : result.onlineCheckRequested
                            ? 'URLhaus (malicious downloads): Unavailable'
                            : 'URLhaus (malicious downloads): Not checked (offline)',
                    isActive: result.urlhausChecked,
                  ),
                  if (result.domainRegisteredAt != null) ...[
                    const SizedBox(height: 6),
                    _DomainAgeRow(registeredAt: result.domainRegisteredAt!),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (result.onlineCheckUsed &&
              !result.webRiskFlagged &&
              result.riskLevel != RiskLevel.safe) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: appColors.cautionBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: appColors.cautionFg.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.bolt_rounded,
                    size: 18,
                    color: appColors.cautionFg,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Caught before browser blocklists — too new for Google’s blocklist yet, but Sniffy spotted warning signs.',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (result.aiExplanation != null &&
              result.aiExplanation!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: appColors.tipBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.manage_search_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'In plain English',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    result.aiExplanation!,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (result.domain.isNotEmpty) ...[
            Text(
              'Website',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            _DomainDisplayText(
              domain: result.domain,
              registrableDomain: result.registrableDomain,
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  'Full Link',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (!widget.isDemo)
                IconButton(
                  tooltip: 'Copy full link',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: result.finalUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Link copied.',
                          style: TextStyle(fontSize: 15),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
          SelectableText(
            result.finalUrl,
            style: TextStyle(
              fontSize: 15.5,
              height: 1.45,
              color: colorScheme.onSurface,
            ),
          ),
          if (!widget.isDemo && result.redirectChain.length > 1) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: appColors.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() {
                        _redirectsExpanded = !_redirectsExpanded;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.alt_route_rounded,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Redirect path (${result.redirectChain.length} steps)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Icon(
                            _redirectsExpanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_redirectsExpanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < result.redirectChain.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${i + 1}. ',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      result.redirectChain[i],
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.35,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (result.cleanedUrl != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: appColors.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.cleaning_services_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tracking tags removed',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          result.cleanedUrl!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy clean link',
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: result.cleanedUrl!));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Clean link copied.',
                            style: TextStyle(fontSize: 15),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
          if (result.networkError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: appColors.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      result.networkError!,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (result.warnings.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'What we noticed',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            for (final warning in result.warnings)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '•  ',
                      style: TextStyle(
                        fontSize: 17,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        warning,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.45,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (!widget.isDemo) ...[
            const SizedBox(height: 18),
            if (result.riskLevel == RiskLevel.high) ...[
              if (widget.onAskFamily != null) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: appColors.surfaceContainer,
                    foregroundColor: colorScheme.onSurface,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: widget.onAskFamily,
                  icon: const Icon(Icons.family_restroom_rounded, size: 18),
                  label: const Text(
                    'Ask family (“Is this safe?”)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: appColors.surfaceContainer,
                  foregroundColor: colorScheme.onSurface,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: widget.onShare,
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: const Text(
                  'Warn a friend',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: appColors.highFg,
                  side: BorderSide(color: appColors.highFg, width: 1.5),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: result.domain.isEmpty
                    ? null
                    : () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('Open risky website?'),
                            content: const Text(
                              'LinkSniff found high-risk warning signs on this link. Opening it could expose you to scams or harmful software.',
                            ),
                            actions: [
                              FilledButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                                child: const Text('Stay safe'),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: appColors.highFg,
                                ),
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(true),
                                child: const Text('Open anyway'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await widget.onOpen(launchTarget);
                        }
                      },
                icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                label: const Text(
                  'Open website anyway',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
              if (widget.onCheckPasswordLeak != null) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: widget.onCheckPasswordLeak,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      Icons.password_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    label: Text(
                      'Typed a password? Check if it leaked',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ] else ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: result.domain.isEmpty
                    ? null
                    : () => widget.onOpen(launchTarget),
                icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                label: Text(
                  result.cleanedUrl != null ? 'Open clean link' : 'Open website',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: appColors.surfaceContainer,
                  foregroundColor: colorScheme.onSurface,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: widget.onShare,
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: const Text(
                  'Share result with a friend',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
              if (result.riskLevel == RiskLevel.caution &&
                  widget.onAskFamily != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: widget.onAskFamily,
                  icon: const Icon(Icons.family_restroom_rounded, size: 18),
                  label: const Text(
                    'Ask family (“Is this safe?”)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _DomainDisplayText extends StatelessWidget {
  const _DomainDisplayText({
    required this.domain,
    required this.registrableDomain,
  });

  final String domain;
  final String? registrableDomain;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reg = registrableDomain;
    if (reg != null &&
        domain.length > reg.length &&
        domain.endsWith('.$reg')) {
      final prefix = domain.substring(0, domain.length - reg.length);
      return Text.rich(
        TextSpan(
          style: const TextStyle(fontFamily: 'monospace'),
          children: [
            TextSpan(
              text: prefix,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            TextSpan(
              text: reg,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
      );
    }

    return Text(
      domain,
      style: TextStyle(
        fontSize: 17,
        fontFamily: 'monospace',
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
    );
  }
}

class _CheckStatusRow extends StatelessWidget {
  const _CheckStatusRow({
    required this.icon,
    required this.iconColor,
    required this.text,
    required this.isActive,
  });

  final IconData icon;
  final Color iconColor;
  final String text;
  final bool isActive;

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
              color:
                  isActive ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _CertificateStatusRow extends StatelessWidget {
  const _CertificateStatusRow({
    required this.certificateValid,
    required this.isHttps,
  });

  final bool? certificateValid;
  final bool isHttps;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    final (icon, color, text, active) = certificateValid == true
        ? (
            Icons.check_circle_rounded,
            appColors.safeFg,
            'Security certificate (HTTPS): Verified',
            true,
          )
        : certificateValid == false
            ? (
                Icons.gpp_bad_rounded,
                appColors.highFg,
                'Security certificate (HTTPS): Invalid or expired',
                true,
              )
            : !isHttps
                ? (
                    Icons.warning_amber_rounded,
                    appColors.cautionFg,
                    'Security certificate: Not encrypted (HTTP)',
                    true,
                  )
                : (
                    Icons.cloud_off_rounded,
                    colorScheme.onSurfaceVariant,
                    'Security certificate (HTTPS): Not verified (offline)',
                    false,
                  );

    return _CheckStatusRow(
      icon: icon,
      iconColor: color,
      text: text,
      isActive: active,
    );
  }
}

class _DomainAgeRow extends StatelessWidget {
  const _DomainAgeRow({required this.registeredAt});

  final DateTime registeredAt;

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final rawDays = DateTime.now().toUtc().difference(registeredAt.toUtc()).inDays;
    final ageDays = rawDays < 0 ? 0 : rawDays;

    final String ageText;
    if (ageDays == 0) {
      ageText = 'Registered today';
    } else if (ageDays == 1) {
      ageText = 'Registered 1 day ago';
    } else if (ageDays < 30) {
      ageText = 'Registered $ageDays days ago';
    } else if (ageDays < 365) {
      final months = (ageDays / 30).floor();
      ageText = months == 1
          ? 'Registered 1 month ago'
          : 'Registered $months months ago';
    } else {
      final years = (ageDays / 365).floor();
      ageText = years == 1
          ? 'Registered 1 year ago'
          : 'Registered $years years ago';
    }

    final (icon, color) = ageDays < 7
        ? (Icons.new_releases_rounded, appColors.highFg)
        : ageDays < 30
            ? (Icons.schedule_rounded, appColors.cautionFg)
            : (Icons.calendar_today_rounded, appColors.safeFg);

    return _CheckStatusRow(
      icon: icon,
      iconColor: color,
      text: 'Domain age: $ageText',
      isActive: true,
    );
  }
}

class _BreachDiscoveryTipCard extends StatelessWidget {
  const _BreachDiscoveryTipCard({
    required this.onTap,
    required this.onDismiss,
  });

  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Material(
      color: appColors.tipBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 19,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Getting lots of scam texts? Your email may be in a breach — check privately in Breach & Safety.',
                  style: TextStyle(
                    fontSize: 12.8,
                    height: 1.32,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickToolsRow extends StatelessWidget {
  const _QuickToolsRow({
    required this.showFamily,
    required this.familyActive,
    required this.historyCount,
    required this.onSafetyTap,
    required this.onHistoryTap,
    required this.onFamilyTap,
  });

  final bool showFamily;
  final bool familyActive;
  final int historyCount;
  final VoidCallback onSafetyTap;
  final VoidCallback onHistoryTap;
  final VoidCallback onFamilyTap;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      Expanded(
        child: _QuickToolTile(
          icon: Icons.security_rounded,
          label: 'Breach & Safety',
          onTap: onSafetyTap,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _QuickToolTile(
          icon: Icons.history_rounded,
          label: historyCount > 0 ? 'History ($historyCount)' : 'History',
          onTap: onHistoryTap,
        ),
      ),
      if (showFamily) ...[
        const SizedBox(width: 10),
        Expanded(
          child: _QuickToolTile(
            icon: Icons.family_restroom_rounded,
            label: 'Family Sharing',
            highlightDot: familyActive,
            onTap: onFamilyTap,
          ),
        ),
      ],
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: tiles,
    ).withIntrinsicHeight();
  }
}

extension _IntrinsicHeightExt on Widget {
  Widget withIntrinsicHeight() => IntrinsicHeight(child: this);
}

class _QuickToolTile extends StatelessWidget {
  const _QuickToolTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlightDot = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlightDot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Material(
      color: appColors.surfaceContainer,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 22, color: colorScheme.primary),
                  if (highlightDot)
                    Positioned(
                      right: -4,
                      top: -2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: appColors.safeFg,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProBadge extends StatelessWidget {
  const _ProBadge({this.muted = false});

  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: muted
            ? colorScheme.onSurfaceVariant.withValues(alpha: 0.14)
            : appColors.safeFg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'Pro',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          height: 1.0,
          color: muted
              ? colorScheme.onSurfaceVariant
              : (isDark ? const Color(0xFF0A1F12) : Colors.white),
        ),
      ),
    );
  }
}

class _FirstAidCard extends StatefulWidget {
  const _FirstAidCard({this.onOpenUrl});

  final Future<void> Function(String url)? onOpenUrl;

  @override
  State<_FirstAidCard> createState() => _FirstAidCardState();
}

class _FirstAidCardState extends State<_FirstAidCard> {
  static const _idcareUrl = 'https://www.idcare.org/';
  static const _scamwatchUrl = 'https://www.scamwatch.gov.au/report-a-scam';

  final _cardKey = GlobalKey();
  late final TapGestureRecognizer _idcareRecognizer;
  late final TapGestureRecognizer _scamwatchRecognizer;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _idcareRecognizer = TapGestureRecognizer()
      ..onTap = () => _launch(_idcareUrl);
    _scamwatchRecognizer = TapGestureRecognizer()
      ..onTap = () => _launch(_scamwatchUrl);
  }

  @override
  void dispose() {
    _idcareRecognizer.dispose();
    _scamwatchRecognizer.dispose();
    super.dispose();
  }

  void _launch(String url) {
    final handler = widget.onOpenUrl;
    if (handler != null) {
      handler(url);
    } else {
      final uri = Uri.tryParse(url);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  void _toggleExpanded() {
    final willExpand = !_expanded;
    setState(() => _expanded = willExpand);
    if (willExpand) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _cardKey.currentContext;
        if (target != null && mounted) {
          Scrollable.ensureVisible(
            target,
            alignment: 0.25,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  static const _steps = [
    'Close the page right away — do not enter passwords, codes, or card details.',
    'If you entered bank or card details, call your bank using the number on the back of your card.',
    'Change the password on any account you typed in, and turn on 2-step verification.',
    'If you shared ID (licence, Medicare, passport), contact IDCARE for free guidance.',
    'Report the text or link to Scamwatch to help protect other Australians.',
  ];

  Widget _buildStepText(
    int index,
    ColorScheme colorScheme,
    _AppSemanticColors appColors,
  ) {
    final baseStyle = TextStyle(
      fontSize: 13.5,
      height: 1.38,
      color: colorScheme.onSurface,
    );
    final linkStyle = baseStyle.copyWith(
      color: appColors.highFg,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: appColors.highFg,
    );

    if (index == 3) {
      return Text.rich(
        TextSpan(
          style: baseStyle,
          children: [
            const TextSpan(
              text: 'If you shared ID (licence, Medicare, passport), contact ',
            ),
            TextSpan(
              text: 'IDCARE',
              style: linkStyle,
              recognizer: _idcareRecognizer,
            ),
            const TextSpan(text: ' for free guidance.'),
          ],
        ),
      );
    }

    if (index == 4) {
      return Text.rich(
        TextSpan(
          style: baseStyle,
          children: [
            const TextSpan(text: 'Report the text or link to '),
            TextSpan(
              text: 'Scamwatch',
              style: linkStyle,
              recognizer: _scamwatchRecognizer,
            ),
            const TextSpan(text: ' to help protect other Australians.'),
          ],
        ),
      );
    }

    return Text(_steps[index], style: baseStyle);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Material(
      key: _cardKey,
      color: appColors.highBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _toggleExpanded,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.medical_services_outlined,
                    size: 20,
                    color: appColors.highFg,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Already clicked a bad link?',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: appColors.highFg,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: appColors.highFg,
                  ),
                ],
              ),
              if (_expanded) ...[
                const SizedBox(height: 10),
                for (var i = 0; i < _steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}. ',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Expanded(
                          child: _buildStepText(i, colorScheme, appColors),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BreachToolsCard extends StatefulWidget {
  const _BreachToolsCard({
    required this.checkedUrl,
    required this.isPro,
    this.showBreachAlerts = false,
    this.inSheet = false,
    required this.maxMonitoredItems,
    required this.planLabel,
    required this.isTestMode,
    required this.breachMonitorService,
    required this.onUpgradeTap,
    required this.onOpenUrl,
  });

  final String? checkedUrl;
  final bool isPro;
  final bool showBreachAlerts;
  final bool inSheet;
  final int maxMonitoredItems;
  final String planLabel;
  final bool isTestMode;
  final BreachMonitorService breachMonitorService;
  final VoidCallback onUpgradeTap;
  final Future<void> Function(String url) onOpenUrl;

  @override
  State<_BreachToolsCard> createState() => _BreachToolsCardState();
}

class _BreachToolsCardState extends State<_BreachToolsCard> {

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final checkedUrl = widget.checkedUrl;

    final safeBrowsingUrl = (checkedUrl != null && checkedUrl.isNotEmpty)
        ? 'https://transparencyreport.google.com/safe-browsing/search?url=${Uri.encodeComponent(checkedUrl)}'
        : 'https://transparencyreport.google.com/safe-browsing/search';

    final groups = [
      (
        heading: 'Check if my email or password leaked',
        items: [
          (
            title: 'Have I Been Pwned',
            subtitle: 'See if your email was exposed in a data breach',
            url: 'https://haveibeenpwned.com/',
            icon: Icons.mark_email_read_outlined,
            inAppPasswordCheck: false,
          ),
          (
            title: 'Pwned Passwords',
            subtitle: 'Check privately in-app if a password leaked',
            url: 'https://haveibeenpwned.com/Passwords',
            icon: Icons.password_outlined,
            inAppPasswordCheck: true,
          ),
          (
            title: 'Mozilla Monitor',
            subtitle: 'Free breach scan and safety alerts',
            url: 'https://monitor.mozilla.org/',
            icon: Icons.privacy_tip_outlined,
            inAppPasswordCheck: false,
          ),
        ],
      ),
      (
        heading: 'Double-check this website',
        items: [
          (
            title: 'Google Safe Browsing',
            subtitle: checkedUrl != null && checkedUrl.isNotEmpty
                ? 'Open this exact link in Google’s checker'
                : 'See if Google flags a website as unsafe',
            url: safeBrowsingUrl,
            icon: Icons.verified_user_outlined,
            inAppPasswordCheck: false,
          ),
          (
            title: 'VirusTotal',
            subtitle: 'Scan a link across 70+ security engines',
            url: 'https://www.virustotal.com/gui/home/url',
            icon: Icons.manage_search_rounded,
            inAppPasswordCheck: false,
          ),
        ],
      ),
      (
        heading: 'Get help or report a scam (Australia)',
        items: [
          (
            title: 'Scamwatch (ACCC)',
            subtitle: 'Report a scam & read latest AU alerts',
            url: 'https://www.scamwatch.gov.au/report-a-scam',
            icon: Icons.report_gmailerrorred_rounded,
            inAppPasswordCheck: false,
          ),
          (
            title: 'Cyber.gov.au (Australian Gov)',
            subtitle: 'Plain-English scam & online safety guides',
            url: 'https://www.cyber.gov.au/',
            icon: Icons.public_rounded,
            inAppPasswordCheck: false,
          ),
          (
            title: 'IDCARE',
            subtitle: 'Free AU identity & scam recovery support',
            url: 'https://www.idcare.org/',
            icon: Icons.support_agent_rounded,
            inAppPasswordCheck: false,
          ),
        ],
      ),
    ];

    final content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.security_rounded, size: 20, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Safety & Breach Checkup',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Trusted tools, one tap away — no account or VPN needed.',
            style: TextStyle(
              fontSize: 13.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (widget.showBreachAlerts) ...[
            const SizedBox(height: 12),
            Material(
              color: appColors.tipBg,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => showBreachAlertsSheet(
                  context,
                  isPro: widget.isPro,
                  maxMonitoredItems: widget.maxMonitoredItems,
                  planLabel: widget.planLabel,
                  isTestMode: widget.isTestMode,
                  service: widget.breachMonitorService,
                  onUpgradeTap: widget.onUpgradeTap,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications_active_outlined,
                        size: 20,
                        color: appColors.tipAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Breach Alerts (Email)',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: appColors.tipAccent
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Pro',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: appColors.tipAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 1),
                            Text(
                              widget.isPro
                                  ? 'Add an email for weekly push alerts'
                                  : 'Get push alerts if your email leaks (opt-in)',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          for (final group in groups) ...[
            const SizedBox(height: 14),
            Text(
              group.heading,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < group.items.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              Material(
                color: appColors.cardSurface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    final item = group.items[i];
                    if (item.inAppPasswordCheck) {
                      showPasswordLeakCheckSheet(
                        context,
                        onOpenExternal: () => widget.onOpenUrl(item.url),
                      );
                    } else {
                      widget.onOpenUrl(item.url);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          group.items[i].icon,
                          size: 22,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      group.items[i].title,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  if (group.items[i].inAppPasswordCheck) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: appColors.safeBg,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'In-app',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: appColors.safeFg,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 1),
                              Text(
                                group.items[i].subtitle,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.3,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          group.items[i].inAppPasswordCheck
                              ? Icons.chevron_right_rounded
                              : Icons.open_in_new_rounded,
                          size: group.items[i].inAppPasswordCheck ? 20 : 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      );
    if (widget.inSheet) {
      return content;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: appColors.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: content,
    );
  }
}

class _TipJarCard extends StatelessWidget {
  const _TipJarCard({
    required this.products,
    required this.isBusy,
    required this.onSelectTip,
  });

  final List<({String id, String label, String price})> products;
  final bool isBusy;
  final Future<void> Function(String productId) onSelectTip;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    final items = products.isNotEmpty
        ? products
        : const [
            (
              id: 'linksniff_tip_coffee',
              label: 'Coffee',
              price: '\$5.99',
            ),
            (
              id: 'linksniff_tip_lunch',
              label: 'Supporter',
              price: '\$9.99',
            ),
          ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: appColors.tipBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.coffee_rounded, size: 20, color: appColors.tipAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Buy me a coffee',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Free with no ads — tips help keep it going.',
            style: TextStyle(
              fontSize: 14,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items)
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: appColors.cardSurface,
                    foregroundColor: colorScheme.onSurface,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: isBusy ? null : () => onSelectTip(item.id),
                  child: Text(
                    '${item.label} • ${item.price}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ShareSheetOnboardingPage extends StatefulWidget {
  const ShareSheetOnboardingPage({
    super.key,
    this.isPinned = false,
    this.hasUsedShareSheet = false,
    this.autoOpenOnLaunch = false,
    this.onMarkPinned,
  });

  static const _guideGifAsset = 'assets/onboarding/pin_share_sheet.gif';

  final bool isPinned;
  final bool hasUsedShareSheet;
  final bool autoOpenOnLaunch;
  final VoidCallback? onMarkPinned;

  @override
  State<ShareSheetOnboardingPage> createState() =>
      _ShareSheetOnboardingPageState();
}

class _ShareSheetOnboardingPageState extends State<ShareSheetOnboardingPage> {
  static const _shareChannel = MethodChannel('linksniff/share');
  bool _isOpeningSheet = false;
  bool _isRequestingTile = false;
  late bool _isPinned;

  @override
  void initState() {
    super.initState();
    _isPinned = widget.isPinned;
    if (widget.autoOpenOnLaunch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openShareSheetGuide();
      });
    }
  }

  Future<void> _openShareSheetGuide() async {
    if (_isOpeningSheet) return;
    _isOpeningSheet = true;
    try {
      await _shareChannel.invokeMethod<bool>(
        'openShareSheetGuide',
        {'url': OnboardingFlowPage.demoScamCheckUrl},
      );
    } catch (_) {
      _isOpeningSheet = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Open Share Sheet works on iPhone.',
            style: TextStyle(fontSize: 15),
          ),
        ),
      );
      return;
    }
    _isOpeningSheet = false;

    if (!mounted || _isPinned) return;

    final pinned = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Did you pin LinkSniff?'),
        content: const Text(
          'If LinkSniff is in your Favourites now, try sharing this pretend link once to feel how fast it checks.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Try again'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Yes, pinned'),
          ),
        ],
      ),
    );

    if (pinned == true && mounted) {
      setState(() => _isPinned = true);
      widget.onMarkPinned?.call();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Now tap "Try sharing a pretend scam" once to test it.',
              style: TextStyle(fontSize: 15),
            ),
            duration: Duration(seconds: 3),
          ),
        );
    }
  }

  Future<void> _requestAddQuickTile() async {
    if (_isRequestingTile) return;
    setState(() => _isRequestingTile = true);
    String? status;
    try {
      status = await _shareChannel.invokeMethod<String>('requestAddQuickTile');
    } catch (_) {
      status = 'unsupported';
    }
    if (!mounted) return;
    setState(() => _isRequestingTile = false);

    final message = switch (status) {
      'added' => 'Sniff Link tile added to Quick Settings',
      'already_added' => 'Sniff Link is already in your Quick Settings.',
      'dismissed' => null,
      _ =>
        'Pull down Quick Settings, tap Edit, and drag Sniff Link into place.',
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(message, style: const TextStyle(fontSize: 15))),
        );
    }
  }

  void _openGifFullscreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const _FullscreenGifPage(
          assetPath: ShareSheetOnboardingPage._guideGifAsset,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    final steps = isIOS
        ? const [
            (
              number: '1',
              text: 'Scroll the app icons right → tap More (•••)',
              icon: Icons.more_horiz_rounded,
            ),
            (
              number: '2',
              text: 'Tap Edit → green + next to LinkSniff',
              icon: Icons.add_circle_outline_rounded,
            ),
            (
              number: '3',
              text: 'Tap Done to keep LinkSniff in your top row',
              icon: Icons.check_circle_outline_rounded,
            ),
          ]
        : const [
            (
              number: '1',
              text: 'Tap Share in any message or browser, then pick LinkSniff.',
              icon: Icons.share_rounded,
            ),
            (
              number: '2',
              text: 'Tip: Long-press LinkSniff to pin it to the top.',
              icon: Icons.push_pin_outlined,
            ),
          ];

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Pin LinkSniff (Optional)',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clean Share Sheet icon preview matching what users see on iOS & Android.
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: appColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: appColors.cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              'assets/icon/linksniff_icon.png',
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'LinkSniff',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Look for LinkSniff in the Share Sheet',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isIOS
                                ? 'Scroll right and tap More (•••) if you don’t see it yet.'
                                : 'Long-press the icon to pin it to your top row.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.3,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Compact habit checklist: Pin it, then actually try it once.
              Row(
                children: [
                  Expanded(
                    child: _SetupStatusPill(
                      label: 'Pinned',
                      done: _isPinned,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SetupStatusPill(
                      label: 'Tested once',
                      done: widget.hasUsedShareSheet,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Pinned steps stay compact so the GIF fits inline below.
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: appColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              steps[i].number,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              steps[i].text,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            steps[i].icon,
                            size: 19,
                            color: colorScheme.primary,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (isIOS) ...[
                const SizedBox(height: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: _openGifFullscreen,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            color: appColors.surfaceContainer,
                            child: Image.asset(
                              ShareSheetOnboardingPage._guideGifAsset,
                              fit: BoxFit.contain,
                            ),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.fullscreen_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Tap to enlarge',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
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
              ] else
                const Spacer(),
              const SizedBox(height: 10),
              Text(
                'No worries if you skip — just copy any link and open LinkSniff anytime.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _openShareSheetGuide,
                icon: Icon(
                  isIOS ? Icons.ios_share_rounded : Icons.share_rounded,
                  size: 18,
                ),
                label: Text(
                  _isPinned
                      ? 'Try sharing a pretend scam'
                      : 'Open Share Sheet',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (!isIOS) ...[
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isRequestingTile ? null : _requestAddQuickTile,
                  icon: const Icon(Icons.dashboard_customize_rounded, size: 18),
                  label: const Text(
                    'Add Sniff Link to Quick Settings',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant,
                  minimumSize: const Size.fromHeight(42),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  _isPinned && widget.hasUsedShareSheet
                      ? 'Done'
                      : 'Skip — I’ll copy & paste instead',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupStatusPill extends StatelessWidget {
  const _SetupStatusPill({required this.label, required this.done});

  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final fg = done ? appColors.safeFg : colorScheme.onSurfaceVariant;
    final bg = done ? appColors.safeBg : appColors.surfaceContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 16,
            color: fg,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _FullscreenGifPage extends StatelessWidget {
  const _FullscreenGifPage({required this.assetPath});

  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 3.0,
                child: Center(
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.gif_box_outlined,
                            size: 56,
                            color: Colors.white70,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Walkthrough GIF not found yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Save your recording to\n$assetPath',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: IconButton.filled(
                tooltip: 'Close fullscreen',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.65),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(44, 44),
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, size: 24),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanLogEntry {
  const _ScanLogEntry({
    required this.url,
    required this.domain,
    required this.riskLevel,
    required this.opened,
    required this.scannedAt,
  });

  final String url;
  final String domain;
  final RiskLevel riskLevel;
  final bool opened;
  final DateTime scannedAt;

  _ScanLogEntry copyWith({bool? opened}) {
    return _ScanLogEntry(
      url: url,
      domain: domain,
      riskLevel: riskLevel,
      opened: opened ?? this.opened,
      scannedAt: scannedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        'domain': domain,
        'riskLevel': riskLevel.name,
        'opened': opened,
        'scannedAt': scannedAt.toIso8601String(),
      };

  static _ScanLogEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final url = raw['url']?.toString() ?? '';
    if (url.isEmpty) return null;
    final riskName = raw['riskLevel']?.toString() ?? 'caution';
    final risk = RiskLevel.values.firstWhere(
      (r) => r.name == riskName,
      orElse: () => RiskLevel.caution,
    );
    final scannedAt = DateTime.tryParse(raw['scannedAt']?.toString() ?? '') ??
        DateTime.now();
    return _ScanLogEntry(
      url: url,
      domain: raw['domain']?.toString() ?? '',
      riskLevel: risk,
      opened: raw['opened'] == true,
      scannedAt: scannedAt,
    );
  }
}

class _ScanLogsSheetContent extends StatelessWidget {
  const _ScanLogsSheetContent({
    required this.logs,
    required this.scrollController,
    required this.onSelectLog,
    required this.onClear,
  });

  final List<_ScanLogEntry> logs;
  final ScrollController scrollController;
  final void Function(_ScanLogEntry entry) onSelectLog;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(Icons.history_rounded, color: colorScheme.primary, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Scan History (${logs.length})',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            if (logs.isNotEmpty)
              TextButton(
                onPressed: onClear,
                child: const Text('Clear all'),
              ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (logs.isEmpty)
          Text(
            'No links scanned yet.',
            style: TextStyle(fontSize: 15, color: colorScheme.onSurfaceVariant),
          )
        else
          for (var i = 0; i < logs.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _ScanLogRow(
              entry: logs[i],
              onTap: () => onSelectLog(logs[i]),
            ),
          ],
      ],
    );
  }
}

class _ScanLogRow extends StatelessWidget {
  const _ScanLogRow({
    required this.entry,
    required this.onTap,
  });

  final _ScanLogEntry entry;
  final VoidCallback onTap;

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    final (riskLabel, riskColor, riskBg, riskIcon) = switch (entry.riskLevel) {
      RiskLevel.safe => (
          'No red flags',
          appColors.safeFg,
          appColors.safeBg,
          Icons.verified_user_rounded,
        ),
      RiskLevel.caution => (
          'Use caution',
          appColors.cautionFg,
          appColors.cautionBg,
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'Scam caught',
          appColors.highFg,
          appColors.highBg,
          Icons.gpp_bad_rounded,
        ),
    };

    return Material(
      color: appColors.cardSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(riskIcon, size: 18, color: riskColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.domain.isNotEmpty ? entry.domain : entry.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatTime(entry.scannedAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                entry.url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: riskBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            riskLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: riskColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: entry.opened
                                ? appColors.openedBadgeBg
                                : appColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            entry.opened ? 'Opened' : 'Not opened',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: entry.opened
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
