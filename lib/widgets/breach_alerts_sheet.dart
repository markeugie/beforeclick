import 'package:flutter/material.dart';

import '../services/breach_monitor_service.dart';

Future<void> showBreachAlertsSheet(
  BuildContext context, {
  required bool isPro,
  required VoidCallback onUpgradeTap,
  int maxMonitoredItems = 1,
  String planLabel = 'Sniffy Personal',
  bool isTestMode = false,
  BreachMonitorService? service,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => BreachAlertsSheet(
      isPro: isPro,
      maxMonitoredItems: maxMonitoredItems,
      planLabel: planLabel,
      isTestMode: isTestMode,
      service: service,
      onUpgradeTap: () {
        Navigator.of(sheetContext).pop();
        onUpgradeTap();
      },
    ),
  );
}

class BreachAlertsSheet extends StatefulWidget {
  const BreachAlertsSheet({
    super.key,
    required this.isPro,
    required this.onUpgradeTap,
    this.maxMonitoredItems = 1,
    this.planLabel = 'Sniffy Personal',
    this.isTestMode = false,
    this.service,
  });

  final bool isPro;
  final VoidCallback onUpgradeTap;
  final int maxMonitoredItems;
  final String planLabel;
  final bool isTestMode;
  final BreachMonitorService? service;

  @override
  State<BreachAlertsSheet> createState() => _BreachAlertsSheetState();
}

class _BreachAlertsSheetState extends State<BreachAlertsSheet> {
  late final BreachMonitorService _service =
      widget.service ?? BreachMonitorService();
  final _valueController = TextEditingController();
  final _otpController = TextEditingController();

  MonitoredKind _kind = MonitoredKind.email;
  List<MonitoredItem> _items = const [];
  OtpChallengeStartResult? _pendingChallenge;
  bool _isLoading = false;
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.isPro) {
      _loadItems();
    }
  }

  @override
  void dispose() {
    _valueController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final items = await _service.listItems();
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } on BreachMonitorException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _startOtp() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final value = _valueController.text.trim();
    if (value.isEmpty) {
      setState(() {
        _error = _kind == MonitoredKind.email
            ? 'Enter your email address first.'
            : 'Enter your phone number first.';
      });
      return;
    }
    if (widget.maxMonitoredItems > 0 &&
        _items.length >= widget.maxMonitoredItems) {
      setState(() {
        _error = widget.maxMonitoredItems == 1
            ? 'Personal plan limit reached (1/1). Upgrade to Sniffy Family to monitor up to 5.'
            : 'Plan limit reached (${_items.length}/${widget.maxMonitoredItems}). Remove one to add another.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      final challenge = await _service.startOtp(kind: _kind, value: value);
      if (!mounted) return;
      setState(() {
        _pendingChallenge = challenge;
        _otpController.clear();
        _isBusy = false;
      });
    } on BreachMonitorException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error = e.message;
      });
    }
  }

  Future<void> _verifyOtp() async {
    final challenge = _pendingChallenge;
    if (challenge == null) return;
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      final item = await _service.verifyOtp(
        monitorId: challenge.monitorId,
        code: _otpController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _items = [item, ..._items.where((e) => e.id != item.id)];
        _pendingChallenge = null;
        _valueController.clear();
        _otpController.clear();
        _isBusy = false;
      });
    } on BreachMonitorException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error = e.message;
      });
    }
  }

  Future<void> _removeItem(MonitoredItem item) async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await _service.removeItem(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items.where((e) => e.id != item.id).toList(growable: false);
        _isBusy = false;
      });
    } on BreachMonitorException catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final safeBg = isDark ? const Color(0xFF12261C) : const Color(0xFFECFDF3);
    final safeFg = isDark ? const Color(0xFF4CC38A) : const Color(0xFF16A34A);
    final highBg = isDark ? const Color(0xFF2E1517) : const Color(0xFFFEF2F2);
    final highFg = isDark ? const Color(0xFFE5484D) : const Color(0xFFDC2626);
    final surfaceContainer =
        isDark ? const Color(0xFF1A1E28) : const Color(0xFFECEFF4);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      child: SingleChildScrollView(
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
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  color: colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Breach Alerts',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      if (widget.isTestMode) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Test mode',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: safeBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: safeFg.withValues(alpha: 0.3)),
              ),
              child: Text(
                'Opt-in push alerts only — no VPN, no SMS reading, no account. Verify an email or phone once and remove it in 1 tap anytime.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.38,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!widget.isPro) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sniffy Pro Feature',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Get a calm push notification if your email or phone shows up in a new public data breach. Backed by Have I Been Pwned (requires recurring monitoring plan).',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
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
                      onPressed: widget.onUpgradeTap,
                      child: const Text('Upgrade to Pro'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              if (widget.isTestMode) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Free HIBP live test mode (OTP: ${HibpTestBreachMonitorService.testOtpCode})',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ActionChip(
                            label: const Text(
                              'account-exists@hibp-integration-tests.com',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: _isBusy || _pendingChallenge != null
                                ? null
                                : () => setState(() {
                                      _kind = MonitoredKind.email;
                                      _valueController.text =
                                          'account-exists@hibp-integration-tests.com';
                                      _error = null;
                                    }),
                          ),
                          ActionChip(
                            label: const Text(
                              'multiple-breaches@hibp-integration-tests.com',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: _isBusy || _pendingChallenge != null
                                ? null
                                : () => setState(() {
                                      _kind = MonitoredKind.email;
                                      _valueController.text =
                                          'multiple-breaches@hibp-integration-tests.com';
                                      _error = null;
                                    }),
                          ),
                          ActionChip(
                            label: const Text(
                              '+61412345678 (demo)',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: _isBusy || _pendingChallenge != null
                                ? null
                                : () => setState(() {
                                      _kind = MonitoredKind.phone;
                                      _valueController.text = '+61412345678';
                                      _error = null;
                                    }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              SegmentedButton<MonitoredKind>(
                segments: const [
                  ButtonSegment(
                    value: MonitoredKind.email,
                    label: Text('Email'),
                    icon: Icon(Icons.email_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: MonitoredKind.phone,
                    label: Text('Phone'),
                    icon: Icon(Icons.phone_outlined, size: 18),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: _isBusy || _pendingChallenge != null
                    ? null
                    : (selection) {
                        setState(() {
                          _kind = selection.first;
                          _valueController.clear();
                          _error = null;
                        });
                      },
              ),
              const SizedBox(height: 12),
              if (_pendingChallenge == null) ...[
                TextField(
                  controller: _valueController,
                  keyboardType: _kind == MonitoredKind.email
                      ? TextInputType.emailAddress
                      : TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: _kind == MonitoredKind.email
                        ? 'you@example.com'
                        : '0412 345 678 or +61412345678',
                    filled: true,
                    fillColor: surfaceContainer,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isBusy ? null : _startOtp,
                  child: Text(
                    _isBusy ? 'Sending code…' : 'Verify & monitor',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
              ] else ...[
                Text(
                  'Enter the 6-digit code sent to ${_pendingChallenge!.maskedLabel}:',
                  style: TextStyle(
                    fontSize: 14,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    hintText: '123456',
                    filled: true,
                    fillColor: surfaceContainer,
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isBusy
                            ? null
                            : () => setState(() {
                                  _pendingChallenge = null;
                                  _error = null;
                                }),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isBusy ? null : _verifyOtp,
                        child: Text(_isBusy ? 'Checking…' : 'Confirm code'),
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 13.5, color: highFg),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Monitored on this phone (${_items.length}/${widget.maxMonitoredItems} · ${widget.planLabel})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_items.isEmpty)
                Text(
                  'Nothing monitored yet. Add your email or phone above to start weekly breach checks.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              else
                for (final item in _items)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: item.breaches.isEmpty ? surfaceContainer : highBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item.kind == MonitoredKind.email
                              ? Icons.email_outlined
                              : Icons.phone_outlined,
                          color: item.breaches.isEmpty
                              ? colorScheme.primary
                              : highFg,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.maskedLabel,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                item.breaches.isEmpty
                                    ? 'No known breaches found'
                                    : 'Found in ${item.breaches.length} breach${item.breaches.length == 1 ? '' : 'es'}: ${item.breaches.take(2).join(', ')}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: item.breaches.isEmpty
                                      ? colorScheme.onSurfaceVariant
                                      : highFg,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _isBusy ? null : () => _removeItem(item),
                          child: const Text('Remove'),
                        ),
                      ],
                    ),
                  ),
            ],
            const SizedBox(height: 12),
            Text(
              'Breach data powered by Have I Been Pwned (requires paid API key in production).',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
