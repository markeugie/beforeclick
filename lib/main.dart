import 'dart:async';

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
    final colorScheme = ColorScheme.fromSeed(seedColor: Colors.indigo);

    return MaterialApp(
      title: 'BeforeClick',
      theme: ThemeData(
        colorScheme: colorScheme,
        useMaterial3: true,
        textTheme: const TextTheme(
          titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          titleMedium: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
          bodyLarge: TextStyle(fontSize: 17, height: 1.45),
          bodyMedium: TextStyle(fontSize: 16, height: 1.45),
          labelLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: colorScheme.outlineVariant),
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

  final _validator = DomainValidator();
  final _urlController = TextEditingController();
  StreamSubscription<List<SharedMediaFile>>? _mediaSub;

  bool _isChecking = false;
  DomainValidationResult? _result;
  String? _lastHandledUrl;
  DateTime? _lastHandledAt;

  @override
  void initState() {
    super.initState();
    _initSharingIntent();
  }

  void _initSharingIntent() {
    _shareChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedUrl' && call.arguments is String) {
        _applySharedUrl(call.arguments as String);
      }
    });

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
  }

  Future<void> _pasteAndInspect() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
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
    _urlController.text = text;
    await _inspectUrl(text);
  }

  void _clear() {
    _urlController.clear();
    setState(() {
      _isChecking = false;
      _result = null;
    });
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

    final fullResult = await _validator.validate(trimmed);
    if (!mounted) return;

    setState(() {
      _isChecking = false;
      _result = fullResult;
    });
  }

  Future<void> _openFinalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _mediaSub?.cancel();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: const Text(
          'BeforeClick',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_urlController.text.isNotEmpty || _result != null)
            TextButton.icon(
              onPressed: _clear,
              icon: const Icon(Icons.close, size: 22),
              label: const Text('Clear', style: TextStyle(fontSize: 16)),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Check a link before opening',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _urlController,
                      style: const TextStyle(fontSize: 17),
                      decoration: InputDecoration(
                        hintText: 'https://example.com',
                        hintStyle: const TextStyle(fontSize: 17),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                      ),
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: _inspectUrl,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _isChecking
                                ? null
                                : () => _inspectUrl(_urlController.text),
                            icon: const Icon(Icons.shield_outlined, size: 22),
                            label: const Text('Check Link'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(116, 52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _isChecking ? null : _pasteAndInspect,
                          icon: const Icon(Icons.content_paste, size: 22),
                          label: const Text('Paste'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_isChecking) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
            ],
            if (_result != null)
              _ResultCard(
                result: _result!,
                onOpen: () => _openFinalUrl(_result!.finalUrl),
              )
            else if (!_isChecking)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.touch_app_outlined,
                        size: 32,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Text(
                          'Share any link from Messages or Safari, or tap Paste above to check if a website looks safe before you open it.',
                          style: TextStyle(fontSize: 16, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            _BreachToolsCard(
              checkedUrl: _result?.finalUrl,
              onOpenUrl: _openFinalUrl,
            ),
          ],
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
          Colors.green.shade800,
          Colors.green.shade50,
          Icons.verified_user,
        ),
      RiskLevel.caution => (
          'Be Careful',
          Colors.orange.shade900,
          Colors.orange.shade50,
          Icons.warning_amber_rounded,
        ),
      RiskLevel.high => (
          'High Risk — Be Careful',
          Colors.red.shade800,
          Colors.red.shade50,
          Icons.gpp_bad,
        ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(14),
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
            const SizedBox(height: 16),
            if (result.domain.isNotEmpty) ...[
              Text(
                'Website',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                result.domain,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              'Full Link',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              result.finalUrl,
              style: const TextStyle(fontSize: 16, height: 1.4),
            ),
            if (result.networkError != null) ...[
              const SizedBox(height: 12),
              Text(
                result.networkError!,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.orange.shade900,
                ),
              ),
            ],
            if (result.warnings.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'What we noticed',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final warning in result.warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  ', style: TextStyle(fontSize: 17)),
                      Expanded(
                        child: Text(
                          warning,
                          style: const TextStyle(fontSize: 16, height: 1.45),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: result.domain.isEmpty ? null : onOpen,
              icon: const Icon(Icons.open_in_browser, size: 22),
              label: const Text('Open Website'),
            ),
          ],
        ),
      ),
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
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.security,
                  size: 26,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Data Breach & Safety Checks',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < tools.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                leading: Icon(tools[i].icon, size: 26),
                title: Text(
                  tools[i].title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  tools[i].subtitle,
                  style: const TextStyle(fontSize: 15, height: 1.35),
                ),
                trailing: const Icon(Icons.open_in_new, size: 20),
                onTap: () => onOpenUrl(tools[i].url),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
