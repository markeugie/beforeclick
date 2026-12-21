import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:url_launcher/url_launcher.dart';

import 'onboarding/onboarding_flow_page.dart';
import 'services/domain_validator.dart';
import 'widgets/splash_loading_screen.dart';

void main() {
  runApp(const BeforeClickApp());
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
    openedBadgeBg: Color(0xFFE8F0FE),
  );

  static const dark = _AppSemanticColors(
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
    openedBadgeBg: Color(0xFF1B2B44),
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

class BeforeClickApp extends StatelessWidget {
  const BeforeClickApp({super.key, this.validator});

  final DomainValidator? validator;

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primaryBlue =
        isDark ? const Color(0xFF8AB4F8) : const Color(0xFF0B57D0);
    final surfaceBg =
        isDark ? const Color(0xFF101418) : const Color(0xFFFFFFFF);
    final semantic = isDark ? _AppSemanticColors.dark : _AppSemanticColors.light;
    final inkPrimary =
        isDark ? const Color(0xFFE8EAED) : const Color(0xFF1F1F1F);
    final inkSecondary =
        isDark ? const Color(0xFFAAB2BC) : const Color(0xFF444746);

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
      outlineVariant:
          isDark ? const Color(0xFF2D353F) : const Color(0xFFDDE3EA),
    );

    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceBg,
      useMaterial3: true,
      extensions: [semantic],
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w600,
          color: inkPrimary,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: inkPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: inkPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 17,
          height: 1.45,
          color: inkPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 16,
          height: 1.45,
          color: inkSecondary,
        ),
        labelLarge: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LinkSniff',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: SplashGate(
        child: LinkInspectorPage(validator: validator),
      ),
    );
  }
}

class LinkInspectorPage extends StatefulWidget {
  const LinkInspectorPage({super.key, this.validator});

  final DomainValidator? validator;

  @override
  State<LinkInspectorPage> createState() => _LinkInspectorPageState();
}

class _LinkInspectorPageState extends State<LinkInspectorPage> {
  static const _shareChannel = MethodChannel('beforeclick/share');
  static const _qrChannel = MethodChannel('beforeclick/qr');
  static const _tipsChannel = MethodChannel('beforeclick/tips');

  late final DomainValidator _validator = widget.validator ?? DomainValidator();
  final _urlController = TextEditingController();
  final _scrollController = ScrollController();
  StreamSubscription<List<SharedMediaFile>>? _mediaSub;

  static const _freeOnlineCheckLimit = 5;
  static const _showTipJar = false;

  bool _isChecking = false;
  bool _onlineCheckEnabled = false;
  bool _shareSheetPinned = false;
  bool _tipInProgress = false;
  int _freeOnlineChecksUsed = 0;
  int _activeScanId = 0;
  String? _scanningUrl;
  String? _inputError;
  List<({String id, String label, String price})> _tipProducts = const [];
  List<_ScanLogEntry> _scanLogs = const [];
  DomainValidationResult? _result;
  String? _lastHandledUrl;
  DateTime? _lastHandledAt;

  @override
  void initState() {
    super.initState();
    _initSharingIntent();
    _loadTipProducts();
    _loadScanLogs();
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
        'purchased' => 'Thank you so much for supporting LinkSniff!',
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

  Future<void> _checkInitialLaunchAndOnboarding() async {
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
      if (Theme.of(context).platform != TargetPlatform.iOS) return;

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

  void _applySharedUrl(String rawUrl) {
    final shared = rawUrl.trim();
    if (shared.isEmpty) return;

    final now = DateTime.now();
    if (_lastHandledUrl == shared &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastHandledUrl = shared;
    _lastHandledAt = now;

    final extracted = DomainValidator.extractUrl(shared) ?? shared;
    _urlController.text = extracted;
    _inspectUrl(extracted);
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
    FocusManager.instance.primaryFocus?.unfocus();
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

    if (text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nothing copied yet. Copy a link first, then tap Paste.',
            style: TextStyle(fontSize: 16),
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
    try {
      final scanned = await _qrChannel.invokeMethod<String>('scanQr');
      final text = scanned?.trim() ?? '';
      if (text.isEmpty) return;
      final extracted = DomainValidator.extractUrl(text) ?? text;
      _urlController.text = extracted;
      await _inspectUrl(extracted);
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message ?? 'Could not open QR scanner.',
            style: const TextStyle(fontSize: 16),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'QR scanning is available on iPhone.',
            style: TextStyle(fontSize: 16),
          ),
        ),
      );
    }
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

  Future<void> _inspectUrl(String rawUrl) async {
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

    if (!_onlineCheckEnabled) {
      _activeScanId++;
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
        _inputError = null;
        _result = localResult;
      });
      _recordScanLog(localResult);
      return;
    }

    if (_freeOnlineChecksUsed >= _freeOnlineCheckLimit) {
      _activeScanId++;
      setState(() {
        _isChecking = false;
        _scanningUrl = null;
      });
      _openPaywall(
        limitNotice:
            "You've used all $_freeOnlineCheckLimit free online checks. Upgrade for unlimited checks.",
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

    final shouldCountOnlineCheck = fullResult.onlineCheckUsed;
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
          onMarkPinned: () => _setShareSheetPinned(true),
        ),
      ),
    );
  }

  void _openFirstLaunchOnboarding() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (onboardingContext) => OnboardingFlowPage(
          onContinueFree: () => Navigator.of(onboardingContext).pop(),
          onPasteOwnLink: () {
            Navigator.of(onboardingContext).pop();
            _pasteAndInspect();
          },
          onOpenShareSheetGuide: () async {
            await Navigator.of(onboardingContext).push(
              MaterialPageRoute<void>(
                builder: (_) => ShareSheetOnboardingPage(
                  isPinned: _shareSheetPinned,
                  autoOpenOnLaunch: true,
                  onMarkPinned: () => _setShareSheetPinned(true),
                ),
              ),
            );
          },
          onStartTrial: (plan) {
            Navigator.of(onboardingContext).pop();
            final planLabel = plan == SubscriptionPlan.lifetime
                ? 'Emergency Kit Pass (\$19.99 AUD one-time)'
                : 'Pro Annual (\$9.99/yr AUD)';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '$planLabel selected — connect your App Store Connect product ID to activate checkout.',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openPaywall({String? limitNotice}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (paywallContext) => PaywallScreen(
          limitNotice: limitNotice,
          onContinueFree: () => Navigator.of(paywallContext).pop(),
          onStartTrial: (plan) {
            Navigator.of(paywallContext).pop();
            final planLabel = plan == SubscriptionPlan.lifetime
                ? 'Emergency Kit Pass (\$19.99 AUD one-time)'
                : 'Pro Annual (\$9.99/yr AUD)';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '$planLabel selected — connect your App Store Connect product ID to activate checkout.',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            );
          },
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

  void _openAllLogsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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

  static const _appShareUrl = 'https://github.com/markeugie/beforeclick';

  Future<void> _shareApp() async {
    try {
      await _shareChannel.invokeMethod<void>('shareApp');
    } catch (_) {
      await _copyShareFallback(
        'Sniff out phishy links before you tap — keep yourself and your friends safe with LinkSniff! $_appShareUrl',
      );
    }
  }

  String _buildResultShareText(DomainValidationResult result) {
    final targetUrl = result.cleanedUrl ?? result.finalUrl;
    final hostLabel =
        result.domain.isNotEmpty ? result.domain : result.finalUrl;

    return switch (result.riskLevel) {
      RiskLevel.safe =>
        'Look, I sniffed this link with LinkSniff and it looks safe:\n$targetUrl\n\nCheck links before you tap: $_appShareUrl',
      RiskLevel.caution =>
        'Heads up — I sniffed $hostLabel with LinkSniff and noticed some caution signs:\n$targetUrl\n\nCheck links before you tap: $_appShareUrl',
      RiskLevel.high =>
        'Careful! I sniffed $hostLabel with LinkSniff and it flagged high-risk warning signs'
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                for (final step in steps)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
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
                            step.number,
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
                                      step.title,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    step.icon,
                                    size: 18,
                                    color: colorScheme.primary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                step.description,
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
                const SizedBox(height: 6),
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
                        Icons.privacy_tip_outlined,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Privacy & limits: With Online Safety Check off, links stay on your device. When on, links are checked via Google Web Risk, URLhaus, and RDAP. LinkSniff spots common warning signs, but always stay cautious with unexpected messages.',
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
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Got it', style: TextStyle(fontSize: 16)),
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
    _mediaSub?.cancel();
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
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: showGreeting
                    ? const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(height: 12),
                          _GeminiGreetingHeader(),
                          SizedBox(height: 20),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              _GeminiPromptComposer(
                controller: _urlController,
                isChecking: _isChecking,
                hasText: hasInput,
                showQrButton: isIOS,
                onChanged: () {
                  setState(() {
                    _inputError = null;
                  });
                },
                onSubmit: () => _inspectUrl(_urlController.text),
                onPaste: _pasteAndInspect,
                onScanQr: _scanQrCode,
                onClear: _clear,
              ),
              if (_inputError != null) ...[
                const SizedBox(height: 10),
                _InlineErrorBanner(message: _inputError!),
              ],
              const SizedBox(height: 12),
              _OnlineCheckToggleCard(
                enabled: _onlineCheckEnabled,
                isChecking: _isChecking,
                freeChecksRemaining:
                    (_freeOnlineCheckLimit - _freeOnlineChecksUsed)
                        .clamp(0, _freeOnlineCheckLimit),
                freeCheckLimit: _freeOnlineCheckLimit,
                onToggle: _toggleOnlineCheck,
                onUpgrade: () => _openPaywall(
                  limitNotice:
                      "You've used all $_freeOnlineCheckLimit free online checks. Upgrade for unlimited checks.",
                ),
              ),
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
                            ),
                          )
                        : const SizedBox.shrink(),
              ),
              _ShareSheetGuideCard(
                isIOS: isIOS,
                isPinned: _shareSheetPinned,
                onOpenGuide: _openOnboarding,
                onTogglePinned: () => _setShareSheetPinned(!_shareSheetPinned),
              ),
              const SizedBox(height: 16),
              _BreachToolsCard(
                checkedUrl: _result?.finalUrl,
                onOpenUrl: _openFinalUrl,
              ),
              const SizedBox(height: 16),
              _ScanLogsCard(
                logs: _scanLogs,
                onSelectLog: _inspectFromHistory,
                onViewAll: _openAllLogsSheet,
                onClear: _clearScanLogs,
              ),
              if (_showTipJar && isIOS) ...[
                const SizedBox(height: 16),
                _TipJarCard(
                  products: _tipProducts,
                  isBusy: _tipInProgress,
                  onSelectTip: _purchaseTip,
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Built with Gemini AI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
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

class _GeminiGreetingHeader extends StatelessWidget {
  const _GeminiGreetingHeader();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xFF1A73E8), Color(0xFF6366F1)],
          ).createShader(bounds),
          child: const Text(
            'Sniff out phishy links',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: -0.5,
              height: 1.2,
            ),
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
    required this.onCancel,
  });

  final String url;
  final VoidCallback onCancel;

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
                  'Scanning link…',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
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
                      'Quick 4-step guide for Safari & SMS',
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
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: appColors.cardSurface,
                        foregroundColor: colorScheme.onSurface,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: isChecking ? null : onPaste,
                      icon: const Icon(Icons.content_paste_rounded, size: 20),
                      label: const Text('Paste', style: TextStyle(fontSize: 16)),
                    ),
                    if (showQrButton)
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: appColors.cardSurface,
                          foregroundColor: colorScheme.onSurface,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: isChecking ? null : onScanQr,
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 20,
                        ),
                        label: const Text(
                          'Scan QR',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Check link',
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
    required this.freeChecksRemaining,
    required this.freeCheckLimit,
    required this.onToggle,
    required this.onUpgrade,
  });

  final bool enabled;
  final bool isChecking;
  final int freeChecksRemaining;
  final int freeCheckLimit;
  final VoidCallback onToggle;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final limitReached = freeChecksRemaining <= 0;
    final accentColor = enabled ? appColors.safeFg : colorScheme.onSurfaceVariant;
    final bgColor = enabled ? appColors.safeBg : appColors.surfaceContainer;

    final subtitle = enabled
        ? (limitReached
            ? 'Free limit reached ($freeCheckLimit/$freeCheckLimit used) — tap to upgrade'
            : 'On: Web Risk, URLhaus, redirects & domain age • $freeChecksRemaining of $freeCheckLimit free left')
        : (limitReached
            ? 'Off: local check only • $freeCheckLimit/$freeCheckLimit free online checks used'
            : 'Off: local check only • $freeChecksRemaining of $freeCheckLimit free online checks left');

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: isChecking ? null : (enabled && limitReached ? onUpgrade : onToggle),
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: appColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  enabled ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                  color: accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Online Safety Check',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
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

class _ResultCard extends StatefulWidget {
  const _ResultCard({
    required this.result,
    required this.onOpen,
    required this.onShare,
  });

  final DomainValidationResult result;
  final Future<void> Function(String url) onOpen;
  final VoidCallback onShare;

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
          'Looks Safe',
          appColors.safeFg,
          appColors.safeBg,
          Icons.verified_user_rounded,
        ),
      RiskLevel.caution => (
          'Low Risk — Use Caution',
          appColors.cautionFg,
          appColors.cautionBg,
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'High Risk — Be Careful',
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
            ),
          ),
          const SizedBox(height: 16),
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
                        Icons.auto_awesome_rounded,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'In plain English',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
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
          if (result.redirectChain.length > 1) ...[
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
          const SizedBox(height: 18),
          if (result.riskLevel == RiskLevel.high) ...[
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: appColors.surfaceContainer,
                foregroundColor: colorScheme.onSurface,
                minimumSize: const Size.fromHeight(48),
                shape: const StadiumBorder(),
              ),
              onPressed: widget.onShare,
              icon: const Icon(Icons.ios_share_rounded, size: 20),
              label: const Text(
                'Warn a Friend',
                style: TextStyle(fontSize: 16),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: appColors.highFg,
                side: BorderSide(color: appColors.highFg, width: 1.5),
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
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
                              child: const Text('Stay Safe'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: appColors.highFg,
                              ),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(true),
                              child: const Text('Open Anyway'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await widget.onOpen(launchTarget);
                      }
                    },
              icon: const Icon(Icons.open_in_browser_rounded, size: 22),
              label: const Text(
                'Open Website Anyway',
                style: TextStyle(fontSize: 17),
              ),
            ),
          ] else ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
              onPressed: result.domain.isEmpty
                  ? null
                  : () => widget.onOpen(launchTarget),
              icon: const Icon(Icons.open_in_browser_rounded, size: 22),
              label: Text(
                result.cleanedUrl != null ? 'Open Clean Link' : 'Open Website',
                style: const TextStyle(fontSize: 17),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: appColors.surfaceContainer,
                foregroundColor: colorScheme.onSurface,
                minimumSize: const Size.fromHeight(48),
                shape: const StadiumBorder(),
              ),
              onPressed: widget.onShare,
              icon: const Icon(Icons.ios_share_rounded, size: 20),
              label: const Text(
                'Share Result with a Friend',
                style: TextStyle(fontSize: 16),
              ),
            ),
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
          children: [
            TextSpan(
              text: prefix,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            TextSpan(
              text: reg,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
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
        fontSize: 19,
        fontWeight: FontWeight.w700,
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

class _BreachToolsCard extends StatelessWidget {
  const _BreachToolsCard({
    required this.checkedUrl,
    required this.onOpenUrl,
  });

  final String? checkedUrl;
  final Future<void> Function(String url) onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    final safeBrowsingUrl = (checkedUrl != null && checkedUrl!.isNotEmpty)
        ? 'https://transparencyreport.google.com/safe-browsing/search?url=${Uri.encodeComponent(checkedUrl!)}'
        : 'https://transparencyreport.google.com/safe-browsing/search';

    final tools = [
      (
        title: 'Cyber.gov.au (Australian Gov)',
        shortLabel: 'Cyber.gov.au',
        subtitle: 'Easy scam, safety, and cyber security guides',
        url: 'https://www.cyber.gov.au/',
        icon: Icons.public_rounded,
      ),
      (
        title: 'Have I Been Pwned',
        shortLabel: 'Email Breach',
        subtitle: 'Check if your email was in a data breach',
        url: 'https://haveibeenpwned.com/',
        icon: Icons.mark_email_read_outlined,
      ),
      (
        title: 'Pwned Passwords',
        shortLabel: 'Passwords',
        subtitle: 'Check if a password was leaked online',
        url: 'https://haveibeenpwned.com/Passwords',
        icon: Icons.password_outlined,
      ),
      (
        title: 'Mozilla Monitor',
        shortLabel: 'Mozilla Monitor',
        subtitle: 'Free data breach scan and alerts',
        url: 'https://monitor.mozilla.org/',
        icon: Icons.privacy_tip_outlined,
      ),
      (
        title: 'Google Safe Browsing',
        shortLabel: 'Safe Browsing',
        subtitle: checkedUrl != null && checkedUrl!.isNotEmpty
            ? 'Check this website in Google Safe Browsing'
            : 'Check if a website is flagged as unsafe',
        url: safeBrowsingUrl,
        icon: Icons.verified_user_outlined,
      ),
      (
        title: 'VirusTotal',
        shortLabel: 'VirusTotal',
        subtitle: 'Scan a link across 70+ security engines',
        url: 'https://www.virustotal.com/gui/home/url',
        icon: Icons.manage_search_rounded,
      ),
    ];

    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: appColors.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.security_rounded, size: 20, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Data Breach & Safety Checks',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 8.0;
              final columns =
                  (constraints.maxWidth < 340 || textScale > 1.2) ? 2 : 3;
              final tileWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final tool in tools)
                    SizedBox(
                      width: tileWidth,
                      child: Tooltip(
                        message: '${tool.title}: ${tool.subtitle}',
                        child: Material(
                          color: appColors.cardSurface,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => onOpenUrl(tool.url),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    tool.icon,
                                    size: 24,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    tool.shortLabel,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      height: 1.2,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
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
              id: 'beforeclick_tip_coffee',
              label: 'Coffee',
              price: '\$5.99',
            ),
            (
              id: 'beforeclick_tip_lunch',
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
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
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
    this.autoOpenOnLaunch = false,
    this.onMarkPinned,
  });

  static const _guideGifAsset = 'assets/onboarding/pin_share_sheet.gif';

  final bool isPinned;
  final bool autoOpenOnLaunch;
  final VoidCallback? onMarkPinned;

  @override
  State<ShareSheetOnboardingPage> createState() =>
      _ShareSheetOnboardingPageState();
}

class _ShareSheetOnboardingPageState extends State<ShareSheetOnboardingPage> {
  static const _shareChannel = MethodChannel('beforeclick/share');
  bool _isOpeningSheet = false;

  @override
  void initState() {
    super.initState();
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
        {'url': 'https://example.com'},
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

    if (!mounted || widget.isPinned) return;

    final pinned = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Did you pin LinkSniff?'),
        content: const Text(
          'If LinkSniff is in Favorites now, you can check links in one tap from Messages, Safari, or WhatsApp.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Try again'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Yes, all set!'),
          ),
        ],
      ),
    );

    if (pinned == true && mounted) {
      widget.onMarkPinned?.call();
      Navigator.of(context).pop();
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

    final steps = [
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
        text: 'Tap Done to save it to Favorites',
        icon: Icons.check_circle_outline_rounded,
      ),
    ];

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Pin LinkSniff in 3 taps',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pinned at the top so steps stay readable above the iOS Share Sheet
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
                      if (i > 0) const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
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
                            child: Text(
                              steps[i].text,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            steps[i].icon,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Follow the 3 steps above while the Share Sheet is open below.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: const StadiumBorder(),
                ),
                onPressed: _openShareSheetGuide,
                icon: const Icon(Icons.ios_share_rounded, size: 20),
                label: const Text(
                  'Open Share Sheet',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                onPressed: _openGifFullscreen,
                icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                label: const Text(
                  'Show me how (GIF)',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant,
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  widget.isPinned ? 'Got it' : "I'll do this later",
                  style: const TextStyle(
                    fontSize: 15,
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

class _ShareSheetGifPreview extends StatelessWidget {
  const _ShareSheetGifPreview({required this.assetPath});

  final String assetPath;

  void _openFullscreen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullscreenGifPage(assetPath: assetPath),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: appColors.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openFullscreen(context),
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 500),
                      child: SizedBox(
                        width: double.infinity,
                        child: Image.asset(
                          assetPath,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 40,
                            ),
                            decoration: BoxDecoration(
                              color: appColors.cardSurface,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.gif_box_outlined,
                                  size: 44,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Walkthrough GIF goes here',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Save your recording to\n$assetPath',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.4,
                                    color: colorScheme.onSurfaceVariant,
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
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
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
                            'Fullscreen',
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
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.play_circle_outline_rounded,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Tap to view fullscreen',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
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

class _ScanLogsCard extends StatelessWidget {
  const _ScanLogsCard({
    required this.logs,
    required this.onSelectLog,
    required this.onViewAll,
    required this.onClear,
  });

  final List<_ScanLogEntry> logs;
  final void Function(_ScanLogEntry entry) onSelectLog;
  final VoidCallback onViewAll;
  final VoidCallback onClear;

  static const _inlineLimit = 3;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;
    final visibleLogs = logs.take(_inlineLimit).toList(growable: false);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: appColors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Recent Scans',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              if (logs.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(44, 44),
                  ),
                  onPressed: onClear,
                  child: const Text(
                    'Clear',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          if (logs.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'No links scanned yet.',
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            for (var i = 0; i < visibleLogs.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _ScanLogRow(
                entry: visibleLogs[i],
                onTap: () => onSelectLog(visibleLogs[i]),
              ),
            ],
            if (logs.length > _inlineLimit) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: onViewAll,
                  child: Text('View all ${logs.length} scans'),
                ),
              ),
            ],
          ],
        ],
      ),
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
          'Looks Safe',
          appColors.safeFg,
          appColors.safeBg,
          Icons.verified_user_rounded,
        ),
      RiskLevel.caution => (
          'Use Caution',
          appColors.cautionFg,
          appColors.cautionBg,
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'High Risk',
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
