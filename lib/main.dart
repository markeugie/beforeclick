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
    return MaterialApp(
      title: 'BeforeClick',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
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
        const SnackBar(content: Text('Clipboard is empty.')),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('BeforeClick'),
        actions: [
          if (_urlController.text.isNotEmpty || _result != null)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.clear),
              onPressed: _clear,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _urlController,
              decoration: InputDecoration(
                labelText: 'Shared or pasted URL',
                hintText: 'https://example.com',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => _inspectUrl(_urlController.text),
                ),
              ),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              onChanged: (_) => setState(() {}),
              onSubmitted: _inspectUrl,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isChecking
                        ? null
                        : () => _inspectUrl(_urlController.text),
                    icon: const Icon(Icons.shield_outlined),
                    label: const Text('Check URL'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _isChecking ? null : _pasteAndInspect,
                  icon: const Icon(Icons.content_paste),
                  label: const Text('Paste'),
                ),
              ],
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
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.link, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Share a link from Safari, or paste/type a URL above to check its domain and redirects before opening.',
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
    final (label, color, icon) = switch (result.riskLevel) {
      RiskLevel.safe => ('Looks Safe', Colors.green, Icons.verified_user),
      RiskLevel.caution => ('Caution', Colors.orange, Icons.warning_amber),
      RiskLevel.high => ('High Risk', Colors.red, Icons.gpp_bad),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: color, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (result.domain.isNotEmpty) ...[
              Text('Domain: ${result.domain}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
            ],
            Text('Destination: ${result.finalUrl}'),
            if (result.networkError != null) ...[
              const SizedBox(height: 8),
              Text(
                result.networkError!,
                style: TextStyle(color: Colors.orange.shade800),
              ),
            ],
            if (result.warnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Findings:',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              for (final warning in result.warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $warning'),
                ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: result.domain.isEmpty ? null : onOpen,
              icon: const Icon(Icons.open_in_browser),
              label: const Text('Open in Browser'),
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
        subtitle: 'Check if your email was exposed in a data breach',
        url: 'https://haveibeenpwned.com/',
        icon: Icons.mark_email_read_outlined,
      ),
      (
        title: 'Pwned Passwords',
        subtitle: 'Check if a password has appeared in known breaches',
        url: 'https://haveibeenpwned.com/Passwords',
        icon: Icons.password_outlined,
      ),
      (
        title: 'Mozilla Monitor',
        subtitle: 'Free data breach scan and exposure alerts',
        url: 'https://monitor.mozilla.org/',
        icon: Icons.privacy_tip_outlined,
      ),
      (
        title: 'Google Safe Browsing',
        subtitle: checkedUrl != null && checkedUrl!.isNotEmpty
            ? 'Check this URL in Google Transparency Report'
            : 'Check if a site is flagged as unsafe',
        url: safeBrowsingUrl,
        icon: Icons.verified_user_outlined,
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.security,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Data Breach & Safety Checks',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final tool in tools)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(tool.icon),
                title: Text(tool.title),
                subtitle: Text(tool.subtitle),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => onOpenUrl(tool.url),
              ),
          ],
        ),
      ),
    );
  }
}
