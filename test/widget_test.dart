import 'dart:async';

import 'package:beforeclick/main.dart';
import 'package:beforeclick/services/domain_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _DelayedFakeValidator extends DomainValidator {
  _DelayedFakeValidator(this.completer);

  final Completer<DomainValidationResult> completer;

  @override
  Future<DomainValidationResult> validate(
    String rawInput, {
    bool checkOnline = false,
  }) {
    if (!checkOnline) {
      return Future.value(validateLocal(rawInput));
    }
    return completer.future;
  }
}

void main() {
  testWidgets(
    'LinkSniff renders inspector UI and iOS onboarding entry',
    (WidgetTester tester) async {
      await tester.pumpWidget(const BeforeClickApp());

      expect(find.text('LinkSniff'), findsOneWidget);
      expect(find.text('Paste or type a website link...'), findsOneWidget);
      expect(find.text('Pin LinkSniff to Share Sheet'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('Invalid text shows inline error instead of High Risk result card',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BeforeClickApp());

    await tester.enterText(find.byType(TextField), 'just some random words');
    await tester.pump();
    await tester.tap(find.byTooltip('Check link'));
    await tester.pumpAndSettle();

    expect(find.textContaining('doesn’t look like a web link'), findsOneWidget);
    expect(find.text('High Risk — Be Careful'), findsNothing);
    expect(find.text('Open Website Anyway'), findsNothing);
  });

  testWidgets('Hides result card while online scan is in progress',
      (WidgetTester tester) async {
    final completer = Completer<DomainValidationResult>();
    final validator = _DelayedFakeValidator(completer);

    await tester.pumpWidget(BeforeClickApp(validator: validator));

    // Turn on Online Safety Check.
    await tester.tap(find.text('Online Safety Check'));
    await tester.pump();

    // Enter a URL and submit.
    await tester.enterText(find.byType(TextField), 'https://example.com');
    await tester.pump();
    await tester.tap(find.byTooltip('Check link'));
    await tester.pump();

    // Scanning card should be visible, and result card must NOT be shown yet.
    expect(find.text('Scanning link…'), findsOneWidget);
    expect(find.text('Looks Safe'), findsNothing);
    expect(find.text('Open Website'), findsNothing);

    // Complete the online check.
    completer.complete(
      const DomainValidationResult(
        originalUrl: 'https://example.com',
        finalUrl: 'https://example.com',
        domain: 'example.com',
        registrableDomain: 'example.com',
        riskLevel: RiskLevel.safe,
        warnings: [],
        redirectChain: ['https://example.com'],
        onlineCheckUsed: true,
        onlineCheckRequested: true,
        certificateValid: true,
        urlhausChecked: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Scanning link…'), findsNothing);
    expect(find.text('Looks Safe'), findsOneWidget);
    expect(find.text('Open Website'), findsOneWidget);
    expect(find.text('Deep Scan • Online & Local'), findsOneWidget);
  });

  testWidgets('Local check extracts URL from message and offers clean link CTA',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BeforeClickApp());

    await tester.enterText(
      find.byType(TextField),
      'Check this out: https://example.com/page?utm_source=sms&id=42!',
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Check link'));
    await tester.pumpAndSettle();

    expect(find.text('Looks Safe'), findsOneWidget);
    expect(find.text('Local Check • On-Device Only'), findsOneWidget);
    expect(find.text('Redirects: Not followed (offline)'), findsOneWidget);
    expect(find.text('Tracking tags removed'), findsOneWidget);
    expect(find.text('Open Clean Link'), findsOneWidget);
  });

  testWidgets('AppBar fits without overflow on narrow 360dp viewport',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const BeforeClickApp());

    await tester.enterText(find.byType(TextField), 'https://example.com');
    await tester.pump();
    await tester.tap(find.byTooltip('Check link'));
    await tester.pumpAndSettle();

    expect(find.text('New check'), findsOneWidget);
    expect(find.byTooltip('How it works'), findsOneWidget);
    expect(find.byTooltip('Share LinkSniff'), findsOneWidget);
    expect(find.byTooltip('Share result with a friend'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Result card share icon invokes shareApp with sniff summary',
      (WidgetTester tester) async {
    const channel = MethodChannel('beforeclick/share');
    final shareCalls = <dynamic>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        if (call.method == 'shareApp') {
          shareCalls.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });

    await tester.pumpWidget(const BeforeClickApp());

    await tester.enterText(
      find.byType(TextField),
      'https://example.com/?utm_source=test',
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Check link'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Share result with a friend'));
    await tester.pumpAndSettle();

    expect(shareCalls, hasLength(1));
    final args = shareCalls.single as Map<dynamic, dynamic>;
    expect(
      args['text'],
      contains('Look, I sniffed this link with LinkSniff and it looks safe:'),
    );
    expect(args['text'], contains('https://example.com/'));
    expect(args['text'], isNot(contains('utm_source')));
  });

  test('DomainValidator.extractUrl extracts URLs from SMS text', () {
    expect(
      DomainValidator.extractUrl(
        'AusPost: Your parcel is waiting https://auspost-track.top/123.',
      ),
      'https://auspost-track.top/123',
    );
    expect(
      DomainValidator.extractUrl('Visit bit.ly/3xyz for details'),
      'bit.ly/3xyz',
    );
    expect(DomainValidator.extractUrl('hello world'), isNull);
  });

  test('DomainValidator flags private/local SSRF targets as high risk',
      () async {
    final validator = DomainValidator();

    for (final url in [
      'http://192.168.1.1/admin',
      'http://127.0.0.1:8080/api',
      'https://localhost/login',
      'http://[::1]/',
    ]) {
      final local = validator.validateLocal(url);
      expect(local.riskLevel, RiskLevel.high, reason: url);

      final online = await validator.validate(url, checkOnline: true);
      expect(online.riskLevel, RiskLevel.high, reason: url);
      expect(online.onlineCheckUsed, isFalse, reason: url);
    }
  });

  test('DomainValidator flags non-ASCII/homograph domains as high risk', () {
    final validator = DomainValidator();
    // Cyrillic 'р' and 'а' look like 'paypal.com'
    final result = validator.validateLocal('https://\u0440\u0430ypal.com');
    expect(result.riskLevel, RiskLevel.high);
  });

  test('DomainValidator avoids brand false positives while catching spoofs',
      () {
    final validator = DomainValidator();

    expect(validator.validateLocal('https://pineapple.com').riskLevel,
        RiskLevel.safe);
    expect(validator.validateLocal('https://amazon.co.uk').riskLevel,
        RiskLevel.safe);

    expect(validator.validateLocal('https://apple-verify.com').riskLevel,
        RiskLevel.high);
    expect(validator.validateLocal('https://applelogin.com').riskLevel,
        RiskLevel.high);
    expect(validator.validateLocal('https://arnazon-support.com').riskLevel,
        RiskLevel.high);
  });
}
