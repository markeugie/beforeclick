import 'package:flutter/material.dart';

import '../services/password_leak_checker.dart';

Future<void> showPasswordLeakCheckSheet(
  BuildContext context, {
  PasswordLeakChecker? checker,
  VoidCallback? onOpenExternal,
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
    builder: (_) => PasswordLeakCheckSheet(
      checker: checker,
      onOpenExternal: onOpenExternal,
    ),
  );
}

class PasswordLeakCheckSheet extends StatefulWidget {
  const PasswordLeakCheckSheet({
    super.key,
    this.checker,
    this.onOpenExternal,
  });

  final PasswordLeakChecker? checker;
  final VoidCallback? onOpenExternal;

  @override
  State<PasswordLeakCheckSheet> createState() => _PasswordLeakCheckSheetState();
}

class _PasswordLeakCheckSheetState extends State<PasswordLeakCheckSheet> {
  late final PasswordLeakChecker _checker =
      widget.checker ?? PasswordLeakChecker();
  final _controller = TextEditingController();

  bool _obscureText = true;
  bool _isChecking = false;
  PasswordLeakCheckResult? _result;
  String? _error;

  @override
  void dispose() {
    _controller.clear();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runCheck() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final password = _controller.text;
    if (password.isEmpty) {
      setState(() {
        _error = 'Type a password first to check if it appeared in a leak.';
        _result = null;
      });
      return;
    }

    setState(() {
      _isChecking = true;
      _error = null;
      _result = null;
    });

    try {
      final result = await _checker.check(password);
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _result = result;
      });
    } on PasswordLeakCheckException catch (e) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _error = e.message;
      });
    }
  }

  void _clear() {
    _controller.clear();
    setState(() {
      _result = null;
      _error = null;
    });
  }

  String _formatCount(int count) {
    final digits = count.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final fromRight = digits.length - i;
      buffer.write(digits[i]);
      if (fromRight > 1 && fromRight % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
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
                  Icons.password_outlined,
                  color: colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Private Password Check',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: safeBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: safeFg.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 19, color: safeFg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Your password never leaves your phone. LinkSniff scrambles it here and only checks the first 5 characters of that code against Have I Been Pwned. Nothing is saved.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.38,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              obscureText: _obscureText,
              enableSuggestions: false,
              autocorrect: false,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _runCheck(),
              onChanged: (_) {
                if (_error != null || _result != null) {
                  setState(() {
                    _error = null;
                    _result = null;
                  });
                }
              },
              decoration: InputDecoration(
                hintText: 'Enter a password to check...',
                filled: true,
                fillColor: surfaceContainer,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                suffixIcon: IconButton(
                  tooltip: _obscureText ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscureText
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscureText = !_obscureText;
                    });
                  },
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: highFg,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isChecking ? null : _runCheck,
              icon: _isChecking
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.verified_user_outlined, size: 18),
              label: Text(
                _isChecking ? 'Checking privately…' : 'Check password safely',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (_result != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _result!.isCompromised ? highBg : safeBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: (_result!.isCompromised ? highFg : safeFg)
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _result!.isCompromised
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_rounded,
                          color: _result!.isCompromised ? highFg : safeFg,
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _result!.isCompromised
                                ? 'This password has been leaked'
                                : 'Not found in known leaks',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: _result!.isCompromised ? highFg : safeFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _result!.isCompromised
                          ? 'Seen ${_formatCount(_result!.exposureCount)} times in public data breaches. Please change it on any important accounts (especially email and banking). A 4-word passphrase is easy to remember and much safer.'
                          : 'Good news — this password didn’t appear in known public data breaches. Still make sure you use a different password for each important account.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.42,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Only code prefix ${_result!.hashPrefix}… was checked',
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _clear,
                        child: const Text('Clear & check another'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Powered by Have I Been Pwned · Pwned Passwords (free k-anonymity check)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (widget.onOpenExternal != null)
              Center(
                child: TextButton(
                  onPressed: widget.onOpenExternal,
                  child: const Text(
                    'Open Pwned Passwords webpage',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
