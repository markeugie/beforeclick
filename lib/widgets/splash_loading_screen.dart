import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1100),
    this.messageInterval = const Duration(milliseconds: 550),
    this.skipTrigger,
  });

  final Widget child;
  final Duration duration;
  final Duration messageInterval;
  final ValueListenable<bool>? skipTrigger;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  static const _messages = [
    'Waking up Sniffy…',
    'Training the nose for phishy links…',
    'Warming up the sniff test…',
    'Putting scammers on a short leash…',
    'Calibrating the bark-o-meter…',
    'Fetching fresh scam alerts…',
    'Teaching the pup to ignore decoy treats…',
    'Sniffing out suspicious tails…',
  ];

  late final List<String> _shuffledMessages;
  int _messageIndex = 0;
  bool _isReady = false;
  bool _showChild = false;
  Timer? _messageTimer;
  Timer? _readyTimer;

  @override
  void initState() {
    super.initState();
    _shuffledMessages = List<String>.from(_messages)..shuffle(Random());
    if (widget.skipTrigger?.value == true) {
      _showChild = true;
      return;
    }
    widget.skipTrigger?.addListener(_onSkipTriggered);
    _messageTimer = Timer.periodic(widget.messageInterval, (_) {
      if (!mounted || _showChild || _isReady) return;
      setState(() {
        _messageIndex = (_messageIndex + 1) % _shuffledMessages.length;
      });
    });
    _readyTimer = Timer(widget.duration, () {
      if (!mounted) return;
      _messageTimer?.cancel();
      setState(() {
        _isReady = true;
        _showChild = true;
      });
    });
  }

  @override
  void didUpdateWidget(covariant SplashGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.skipTrigger != widget.skipTrigger) {
      oldWidget.skipTrigger?.removeListener(_onSkipTriggered);
      widget.skipTrigger?.addListener(_onSkipTriggered);
      if (widget.skipTrigger?.value == true) {
        _handleStart();
      }
    }
  }

  void _onSkipTriggered() {
    if (widget.skipTrigger?.value == true) {
      _handleStart();
    }
  }

  void _handleStart() {
    if (!mounted) return;
    _messageTimer?.cancel();
    _readyTimer?.cancel();
    setState(() {
      _showChild = true;
    });
  }

  @override
  void dispose() {
    widget.skipTrigger?.removeListener(_onSkipTriggered);
    _messageTimer?.cancel();
    _readyTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _showChild
          ? KeyedSubtree(
              key: const ValueKey('app_ready'),
              child: widget.child,
            )
          : SplashLoadingScreen(
              key: const ValueKey('splash_loading'),
              message: _shuffledMessages[_messageIndex],
              isReady: _isReady,
              onStart: _handleStart,
            ),
    );
  }
}

class SplashLoadingScreen extends StatelessWidget {
  const SplashLoadingScreen({
    super.key,
    required this.message,
    required this.isReady,
    required this.onStart,
  });

  final String message;
  final bool isReady;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hairline = (isDark ? const Color(0xFFEEF0F5) : const Color(0xFF111827))
        .withValues(alpha: 0.08);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onStart,
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 360),
                      curve: const Cubic(0.22, 1, 0.36, 1),
                      builder: (context, value, child) => Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(0, 8 * (1 - value)),
                          child: child,
                        ),
                      ),
                      child: Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: hairline),
                          boxShadow: isDark
                              ? null
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(23),
                          child: Image.asset(
                            'assets/icon/linksniff_icon.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'LinkSniff',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: 32,
                child: SizedBox(
                  height: 104,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: const Cubic(0.22, 1, 0.36, 1),
                    switchOutCurve: Curves.easeIn,
                    child: isReady
                        ? Column(
                            key: const ValueKey('ready_cta'),
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                'Sniffy is ready',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: onStart,
                                icon: const Icon(Icons.pets_rounded, size: 18),
                                label: const Text(
                                  'Start sniffing',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            key: const ValueKey('loading_state'),
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 144,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    minHeight: 4,
                                    backgroundColor: colorScheme.outlineVariant,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                height: 44,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 240),
                                  transitionBuilder: (child, animation) {
                                    return FadeTransition(
                                      opacity: animation,
                                      child: SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(0, 0.2),
                                          end: Offset.zero,
                                        ).animate(animation),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: Text(
                                    message,
                                    key: ValueKey(message),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                      height: 1.4,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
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
