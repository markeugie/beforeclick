import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:url_launcher/url_launcher.dart';

import 'services/domain_validator.dart';

void main() {
  runApp(const BeforeClickApp());
}

class BeforeClickApp extends StatelessWidget {
  const BeforeClickApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF0B57D0);
    const surfaceBg = Color(0xFFFFFFFF);
    const surfaceContainer = Color(0xFFF0F4F9);
    const inkPrimary = Color(0xFF1F1F1F);
    const inkSecondary = Color(0xFF444746);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryBlue,
      brightness: Brightness.light,
      surface: surfaceBg,
    ).copyWith(
      primary: primaryBlue,
      surface: surfaceBg,
      surfaceContainerHighest: surfaceContainer,
      onSurface: inkPrimary,
      onSurfaceVariant: inkSecondary,
      outlineVariant: const Color(0xFFDDE3EA),
    );

    return MaterialApp(
      title: 'LinkSniff',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: surfaceBg,
        useMaterial3: true,
        textTheme: const TextTheme(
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
          labelLarge: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      home: const LinkInspectorPage(),
    );
  }
}

class LinkInspectorPage extends StatefulWidget {
  const LinkInspectorPage({super.key});

  @override
  State<LinkInspectorPage> createState() => _LinkInspectorPageState();
}

class _LinkInspectorPageState extends State<LinkInspectorPage> {
  static const _shareChannel = MethodChannel('beforeclick/share');
  static const _qrChannel = MethodChannel('beforeclick/qr');
  static const _tipsChannel = MethodChannel('beforeclick/tips');

  final _validator = DomainValidator();
  final _urlController = TextEditingController();
  final _scrollController = ScrollController();
  StreamSubscription<List<SharedMediaFile>>? _mediaSub;

  bool _isChecking = false;
  bool _onlineCheckEnabled = false;
  bool _shareSheetPinned = false;
  bool _tipInProgress = false;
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
    final index = _scanLogs.indexWhere((e) => e.url == url && !e.opened);
    if (index == -1) return;
    final updated = List<_ScanLogEntry>.from(_scanLogs);
    updated[index] = updated[index].copyWith(opened: true);
    setState(() {
      _scanLogs = updated;
    });
    _saveScanLogs(updated);
  }

  void _clearScanLogs() {
    setState(() {
      _scanLogs = const [];
    });
    _saveScanLogs(const []);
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
            parsed.add((id: id, label: label.isEmpty ? 'Tip' : label, price: price));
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

    _shareChannel.invokeMethod<String>('getInitialSharedUrl').then((url) {
      if (url != null && url.trim().isNotEmpty) {
        _applySharedUrl(url);
      }
    }).catchError((_) {});

    _mediaSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      _handleSharedFiles,
      onError: (_) {},
    );

    ReceiveSharingIntent.instance.getInitialMedia().then((files) {
      _handleSharedFiles(files);
      ReceiveSharingIntent.instance.reset();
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

    _urlController.text = shared;
    _inspectUrl(shared);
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

    setState(() {
      _urlController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
    await _inspectUrl(text);
  }

  Future<void> _scanQrCode() async {
    try {
      final scanned = await _qrChannel.invokeMethod<String>('scanQr');
      final text = scanned?.trim() ?? '';
      if (text.isEmpty) return;
      _urlController.text = text;
      await _inspectUrl(text);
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
    _urlController.clear();
    setState(() {
      _isChecking = false;
      _result = null;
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
            'Online Web Risk enabled. Add --dart-define=WEB_RISK_API_KEY=... to run live lookups.',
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
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;

    final localResult = _validator.validateLocal(trimmed);
    setState(() {
      _isChecking = localResult.domain.isNotEmpty;
      _result = localResult;
    });

    if (localResult.domain.isEmpty) return;

    final fullResult = await _validator.validate(
      trimmed,
      checkOnline: _onlineCheckEnabled,
    );
    if (!mounted) return;

    setState(() {
      _isChecking = false;
      _result = fullResult;
    });
    _recordScanLog(fullResult);
  }

  Future<void> _openCheckedUrl(String url) async {
    _markLogOpened(url);
    await _openFinalUrl(url);
  }

  Future<void> _openFinalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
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

  Future<void> _shareApp() async {
    try {
      await _shareChannel.invokeMethod<void>('shareApp');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open Share Sheet.',
            style: TextStyle(fontSize: 16),
          ),
        ),
      );
    }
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

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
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
                      color: const Color(0xFFDDE3EA),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: Color(0xFF0B57D0),
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'How LinkSniff works',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F1F1F),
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
                const Text(
                  'LinkSniff checks links before you tap them.',
                  style: TextStyle(
                    fontSize: 16,
                    color: Color(0xFF444746),
                  ),
                ),
                const SizedBox(height: 14),
                for (final step in steps)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F4F9),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0B57D0),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            step.number,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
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
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1F1F1F),
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    step.icon,
                                    size: 18,
                                    color: const Color(0xFF0B57D0),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                step.description,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.35,
                                  color: Color(0xFF444746),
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
                    backgroundColor: const Color(0xFF0B57D0),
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
    final hasInput = _urlController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icon/linksniff_icon.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'LinkSniff',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          if (_result != null || hasInput)
            TextButton(
              onPressed: _clear,
              child: const Text('New check', style: TextStyle(fontSize: 15)),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              avatar: Icon(
                Icons.ios_share_rounded,
                size: 18,
                color: colorScheme.primary,
              ),
              label: const Text('Share'),
              backgroundColor: colorScheme.surfaceContainerHighest,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              onPressed: _shareApp,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showHowItWorksSheet(context),
        tooltip: 'How it works',
        backgroundColor: const Color(0xFF0B57D0),
        foregroundColor: Colors.white,
        elevation: 2,
        shape: const CircleBorder(),
        child: const Icon(Icons.info_outline_rounded, size: 26),
      ),
      body: SafeArea(
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          children: [
            if (_result == null && !_isChecking) ...[
              const SizedBox(height: 12),
              const _GeminiGreetingHeader(),
              const SizedBox(height: 20),
            ],
            _GeminiPromptComposer(
              controller: _urlController,
              isChecking: _isChecking,
              hasText: hasInput,
              onChanged: () => setState(() {}),
              onSubmit: () => _inspectUrl(_urlController.text),
              onPaste: _pasteAndInspect,
              onScanQr: _scanQrCode,
              onClear: _clear,
            ),
            const SizedBox(height: 12),
            _OnlineCheckToggleCard(
              enabled: _onlineCheckEnabled,
              isChecking: _isChecking,
              onToggle: _toggleOnlineCheck,
            ),
            const SizedBox(height: 12),
            if (_isChecking || _result != null) ...[
              if (_isChecking) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LinearProgressIndicator(minHeight: 4),
                ),
                const SizedBox(height: 12),
              ],
              if (_result != null) ...[
                _ResultCard(
                  result: _result!,
                  onOpen: () => _openCheckedUrl(_result!.finalUrl),
                ),
                const SizedBox(height: 16),
              ],
            ],
            _ShareSheetGuideCard(
              isPinned: _shareSheetPinned,
              onOpenGuide: _openOnboarding,
              onTogglePinned: () => _setShareSheetPinned(!_shareSheetPinned),
            ),
            const SizedBox(height: 20),
            _BreachToolsCard(
              checkedUrl: _result?.finalUrl,
              onOpenUrl: _openFinalUrl,
            ),
            const SizedBox(height: 16),
            _TipJarCard(
              products: _tipProducts,
              isBusy: _tipInProgress,
              onSelectTip: _purchaseTip,
            ),
            const SizedBox(height: 16),
            _ScanLogsCard(
              logs: _scanLogs,
              onClear: _clearScanLogs,
            ),
            const SizedBox(height: 18),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: Color(0xFF0B57D0),
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Built with Gemini AI',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF444746),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GeminiGreetingHeader extends StatelessWidget {
  const _GeminiGreetingHeader();

  @override
  Widget build(BuildContext context) {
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
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _ShareSheetGuideCard extends StatelessWidget {
  const _ShareSheetGuideCard({
    required this.isPinned,
    required this.onOpenGuide,
    required this.onTogglePinned,
  });

  final bool isPinned;
  final VoidCallback onOpenGuide;
  final VoidCallback onTogglePinned;

  @override
  Widget build(BuildContext context) {
    if (isPinned) {
      return Material(
        color: const Color(0xFFF0F4F9),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onOpenGuide,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: Color(0xFF137333),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Pinned to Share Sheet',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF444746),
                    ),
                  ),
                ),
                const Text(
                  'View guide',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0B57D0),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: Color(0xFF0B57D0),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: const Color(0xFFF0F4F9),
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
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.star_outline_rounded,
                  color: Color(0xFF0B57D0),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pin LinkSniff to Share Sheet',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F1F1F),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Quick 4-step guide for Safari & SMS',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF444746),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF0B57D0),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 36),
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
    required this.onChanged,
    required this.onSubmit,
    required this.onPaste,
    required this.onScanQr,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool isChecking;
  final bool hasText;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;
  final VoidCallback onPaste;
  final VoidCallback onScanQr;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F9),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            style: const TextStyle(fontSize: 18, color: Color(0xFF1F1F1F)),
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Paste or type a website link...',
              hintStyle: const TextStyle(
                fontSize: 18,
                color: Color(0xFF747775),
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
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1F1F1F),
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: isChecking ? null : onPaste,
                      icon: const Icon(Icons.content_paste_rounded, size: 20),
                      label: const Text('Paste', style: TextStyle(fontSize: 16)),
                    ),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1F1F1F),
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: isChecking ? null : onScanQr,
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                      label: const Text('Scan QR', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Check link',
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF0B57D0),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFDDE3EA),
                  disabledForegroundColor: const Color(0xFF747775),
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
    required this.onToggle,
  });

  final bool enabled;
  final bool isChecking;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final accentColor =
        enabled ? const Color(0xFF137333) : const Color(0xFF747775);
    final bgColor =
        enabled ? const Color(0xFFE6F4EA) : const Color(0xFFF0F4F9);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: isChecking ? null : onToggle,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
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
                    const Text(
                      'Online Safety Check',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F1F1F),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      enabled
                          ? 'On: Web Risk, URLhaus & domain age'
                          : 'Off: local check only — links stay on your phone',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF444746),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: enabled,
                onChanged: isChecking ? null : (_) => onToggle(),
                activeThumbColor: Colors.white,
                activeTrackColor: const Color(0xFF137333),
                inactiveThumbColor: const Color(0xFF747775),
                inactiveTrackColor: const Color(0xFFE2E6EB),
                trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.onOpen,
  });

  final DomainValidationResult result;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final (label, color, bgColor, icon) = switch (result.riskLevel) {
      RiskLevel.safe => (
          'Looks Safe',
          const Color(0xFF137333),
          const Color(0xFFE6F4EA),
          Icons.verified_user_rounded,
        ),
      RiskLevel.caution => (
          'Low Risk — Use Caution',
          const Color(0xFFB06000),
          const Color(0xFFFEF7E0),
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'High Risk — Be Careful',
          const Color(0xFFC5221F),
          const Color(0xFFFCE8E6),
          Icons.gpp_bad_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFDDE3EA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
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
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: result.onlineCheckUsed
                  ? const Color(0xFFE6F4EA)
                  : const Color(0xFFF0F4F9),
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
                        color: result.onlineCheckUsed
                            ? const Color(0xFF137333)
                            : const Color(0xFF747775),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      result.onlineCheckUsed
                          ? 'Deep Scan • Google Web Risk'
                          : 'Basic Local Check',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: result.onlineCheckUsed
                            ? const Color(0xFF137333)
                            : const Color(0xFF444746),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: Color(0xFF137333),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Structure, lookalikes & redirects: Checked',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _CertificateStatusRow(
                  certificateValid: result.certificateValid,
                  isHttps: result.finalUrl.startsWith('https://'),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      result.onlineCheckUsed
                          ? Icons.verified_rounded
                          : Icons.lock_outline_rounded,
                      size: 18,
                      color: result.onlineCheckUsed
                          ? const Color(0xFF137333)
                          : const Color(0xFF747775),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result.onlineCheckUsed
                            ? 'Google Web Risk (scams & phishing): Verified'
                            : 'Google Web Risk (scams & phishing): Not checked',
                        style: TextStyle(
                          fontSize: 14,
                          color: result.onlineCheckUsed
                              ? const Color(0xFF1F1F1F)
                              : const Color(0xFF444746),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      result.urlhausChecked
                          ? Icons.verified_rounded
                          : Icons.lock_outline_rounded,
                      size: 18,
                      color: result.urlhausChecked
                          ? const Color(0xFF137333)
                          : const Color(0xFF747775),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result.urlhausChecked
                            ? 'URLhaus (malicious downloads): Verified'
                            : 'URLhaus (malicious downloads): Not checked',
                        style: TextStyle(
                          fontSize: 14,
                          color: result.urlhausChecked
                              ? const Color(0xFF1F1F1F)
                              : const Color(0xFF444746),
                        ),
                      ),
                    ),
                  ],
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
                color: const Color(0xFFF3F6FC),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 18,
                        color: Color(0xFF0B57D0),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'In plain English',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0B57D0),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    result.aiExplanation!,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (result.domain.isNotEmpty) ...[
            const Text(
              'Website',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF444746),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              result.domain,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F1F1F),
              ),
            ),
            const SizedBox(height: 14),
          ],
          const Text(
            'Full Link',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF444746),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            result.finalUrl,
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              color: Color(0xFF1F1F1F),
            ),
          ),
          if (result.cleanedUrl != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F4F9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cleaning_services_outlined,
                    size: 18,
                    color: Color(0xFF0B57D0),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tracking tags removed',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0B57D0),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          result.cleanedUrl!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF444746),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy clean link',
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: Color(0xFF0B57D0),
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
                color: const Color(0xFFF0F4F9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Color(0xFF444746),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      result.networkError!,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: Color(0xFF444746),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (result.warnings.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'What we noticed',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F1F1F),
              ),
            ),
            const SizedBox(height: 8),
            for (final warning in result.warnings)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '•  ',
                      style: TextStyle(fontSize: 17, color: Color(0xFF444746)),
                    ),
                    Expanded(
                      child: Text(
                        warning,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.45,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 18),
          if (result.riskLevel == RiskLevel.high)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFC5221F),
                side: const BorderSide(color: Color(0xFFC5221F), width: 1.5),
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
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF0B57D0),
                              ),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(false),
                              child: const Text('Stay Safe'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFC5221F),
                              ),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(true),
                              child: const Text('Open Anyway'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        onOpen();
                      }
                    },
              icon: const Icon(Icons.open_in_browser_rounded, size: 22),
              label: const Text(
                'Open Website Anyway',
                style: TextStyle(fontSize: 17),
              ),
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0B57D0),
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
              onPressed: result.domain.isEmpty ? null : onOpen,
              icon: const Icon(Icons.open_in_browser_rounded, size: 22),
              label: const Text('Open Website', style: TextStyle(fontSize: 17)),
            ),
        ],
      ),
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
    final (icon, color, text) = certificateValid == true
        ? (
            Icons.check_circle_rounded,
            const Color(0xFF137333),
            'Security certificate (HTTPS): Verified',
          )
        : certificateValid == false
            ? (
                Icons.gpp_bad_rounded,
                const Color(0xFFC5221F),
                'Security certificate (HTTPS): Invalid or expired',
              )
            : !isHttps
                ? (
                    Icons.warning_amber_rounded,
                    const Color(0xFFB06000),
                    'Security certificate: Not encrypted (HTTP)',
                  )
                : (
                    Icons.lock_outline_rounded,
                    const Color(0xFF747775),
                    'Security certificate (HTTPS): Not verified',
                  );

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: certificateValid != null || !isHttps
                  ? const Color(0xFF1F1F1F)
                  : const Color(0xFF444746),
            ),
          ),
        ),
      ],
    );
  }
}

class _DomainAgeRow extends StatelessWidget {
  const _DomainAgeRow({required this.registeredAt});

  final DateTime registeredAt;

  @override
  Widget build(BuildContext context) {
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
        ? (Icons.new_releases_rounded, const Color(0xFFC5221F))
        : ageDays < 30
            ? (Icons.schedule_rounded, const Color(0xFFB06000))
            : (Icons.calendar_today_rounded, const Color(0xFF137333));

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Domain age: $ageText',
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF1F1F1F),
            ),
          ),
        ),
      ],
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
    final safeBrowsingUrl = (checkedUrl != null && checkedUrl!.isNotEmpty)
        ? 'https://transparencyreport.google.com/safe-browsing/search?url=${Uri.encodeComponent(checkedUrl!)}'
        : 'https://transparencyreport.google.com/safe-browsing/search';

    final tools = [
      (
        title: 'Cyber.gov.au (Australian Gov)',
        subtitle: 'Easy scam, safety, and cyber security guides',
        url: 'https://www.cyber.gov.au/',
        icon: Icons.public_rounded,
      ),
      (
        title: 'Have I Been Pwned',
        subtitle: 'Check if your email was in a data breach',
        url: 'https://haveibeenpwned.com/',
        icon: Icons.mark_email_read_outlined,
      ),
      (
        title: 'Pwned Passwords',
        subtitle: 'Check if a password was leaked online',
        url: 'https://haveibeenpwned.com/Passwords',
        icon: Icons.password_outlined,
      ),
      (
        title: 'Mozilla Monitor',
        subtitle: 'Free data breach scan and alerts',
        url: 'https://monitor.mozilla.org/',
        icon: Icons.privacy_tip_outlined,
      ),
      (
        title: 'Google Safe Browsing',
        subtitle: checkedUrl != null && checkedUrl!.isNotEmpty
            ? 'Check this website in Google Safe Browsing'
            : 'Check if a website is flagged as unsafe',
        url: safeBrowsingUrl,
        icon: Icons.verified_user_outlined,
      ),
      (
        title: 'VirusTotal',
        subtitle: 'Scan a link across 70+ security engines',
        url: 'https://www.virustotal.com/gui/home/url',
        icon: Icons.manage_search_rounded,
      ),
    ];

    const shortLabels = [
      'Cyber.gov.au',
      'Email Breach',
      'Passwords',
      'Mozilla Monitor',
      'Safe Browsing',
      'VirusTotal',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F9),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.security_rounded, size: 20, color: Color(0xFF0B57D0)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Data Breach & Safety Checks',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tools.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.18,
            ),
            itemBuilder: (_, i) {
              final tool = tools[i];
              final label = i < shortLabels.length ? shortLabels[i] : tool.title;
              return Tooltip(
                message: '${tool.title}: ${tool.subtitle}',
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onOpenUrl(tool.url),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            tool.icon,
                            size: 24,
                            color: const Color(0xFF0B57D0),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                              color: Color(0xFF1F1F1F),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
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
        color: const Color(0xFFFEF7E0),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.coffee_rounded, size: 20, color: Color(0xFFB06000)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Buy me a coffee',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Free with no ads — tips help keep it going.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF444746),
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
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1F1F1F),
                    minimumSize: const Size(0, 40),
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

class ShareSheetOnboardingPage extends StatelessWidget {
  const ShareSheetOnboardingPage({
    super.key,
    this.isPinned = false,
    this.onMarkPinned,
  });

  final bool isPinned;
  final VoidCallback? onMarkPinned;

  @override
  Widget build(BuildContext context) {
    final steps = [
      (
        number: '1',
        title: 'Open any Share Sheet',
        description:
            'In Safari or Messages, tap Share (or touch and hold a link, then tap Share...).',
        icon: Icons.ios_share_rounded,
      ),
      (
        number: '2',
        title: 'Scroll right and tap More',
        description:
            'Swipe to the end of the app icons row and tap More (•••).',
        icon: Icons.more_horiz_rounded,
      ),
      (
        number: '3',
        title: 'Add LinkSniff to Favorites',
        description:
            'Tap Edit in the top right, then tap the green + next to LinkSniff.',
        icon: Icons.add_circle_outline_rounded,
      ),
      (
        number: '4',
        title: 'Move it to the top',
        description:
            'Drag the ≡ handle next to LinkSniff to the top of Favorites and tap Done.',
        icon: Icons.drag_handle_rounded,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Pin to Share Sheet',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            const Text(
              'Check links in one tap from Safari, Messages, or WhatsApp.',
              style: TextStyle(
                fontSize: 17,
                height: 1.45,
                color: Color(0xFF444746),
              ),
            ),
            const SizedBox(height: 18),
            for (final step in steps) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F4F9),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0B57D0),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        step.number,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  step.title,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1F1F1F),
                                  ),
                                ),
                              ),
                              Icon(
                                step.icon,
                                size: 22,
                                color: const Color(0xFF0B57D0),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            step.description,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.45,
                              color: Color(0xFF444746),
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
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0B57D0),
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
              onPressed: () {
                if (!isPinned) {
                  onMarkPinned?.call();
                }
                Navigator.of(context).pop();
              },
              child: Text(
                isPinned ? 'Got it' : "I've pinned it",
                style: const TextStyle(fontSize: 17),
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
    required this.onClear,
  });

  final List<_ScanLogEntry> logs;
  final VoidCallback onClear;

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
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                size: 20,
                color: Color(0xFF0B57D0),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Scan Logs',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ),
              if (logs.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF0B57D0),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                  ),
                  onPressed: onClear,
                  child: const Text(
                    'Clear',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          if (logs.isEmpty) ...[
            const SizedBox(height: 6),
            const Text(
              'No links scanned yet.',
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF444746),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            for (var i = 0; i < logs.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _buildLogRow(logs[i]),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildLogRow(_ScanLogEntry entry) {
    final (riskLabel, riskColor, riskBg, riskIcon) = switch (entry.riskLevel) {
      RiskLevel.safe => (
          'Looks Safe',
          const Color(0xFF137333),
          const Color(0xFFE6F4EA),
          Icons.verified_user_rounded,
        ),
      RiskLevel.caution => (
          'Use Caution',
          const Color(0xFFB06000),
          const Color(0xFFFEF7E0),
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'High Risk',
          const Color(0xFFC5221F),
          const Color(0xFFFCE8E6),
          Icons.gpp_bad_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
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
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatTime(entry.scannedAt),
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF747775),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            entry.url,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF444746),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: entry.opened
                      ? const Color(0xFFE8F0FE)
                      : const Color(0xFFF0F4F9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  entry.opened ? 'Opened' : 'Not opened',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: entry.opened
                        ? const Color(0xFF0B57D0)
                        : const Color(0xFF444746),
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
