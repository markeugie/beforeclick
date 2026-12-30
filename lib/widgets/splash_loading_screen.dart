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

class SplashLoadingScreen extends StatefulWidget {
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
  State<SplashLoadingScreen> createState() => _SplashLoadingScreenState();
}

class _SplashLoadingScreenState extends State<SplashLoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  late final Animation<double> _scaleAnimation = Tween<double>(
    begin: 0.96,
    end: 1.03,
  ).animate(
    CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
  );

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onStart,
        child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.primary.withValues(
                              alpha: isDark ? 0.28 : 0.18,
                            ),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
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
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 28,
              right: 28,
              bottom: 32,
              child: SizedBox(
                height: 100,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: widget.isReady
                      ? Column(
                          key: const ValueKey('ready_cta'),
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              'Sniffy is ready.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(54),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: widget.onStart,
                              icon: const Icon(Icons.pets_rounded, size: 20),
                              label: const Text(
                                'Start sniffing',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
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
                              width: 140,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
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
                                duration: const Duration(milliseconds: 280),
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, 0.25),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  );
                                },
                                child: Text(
                                  widget.message,
                                  key: ValueKey(widget.message),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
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
