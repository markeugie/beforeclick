import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linksniff/main.dart';
import 'package:linksniff/onboarding/onboarding_flow_page.dart';
import 'package:linksniff/services/breach_monitor_service.dart';
import 'package:linksniff/services/domain_validator.dart';
import 'package:linksniff/services/password_leak_checker.dart';
import 'package:linksniff/widgets/breach_alerts_sheet.dart';
import 'package:linksniff/widgets/password_leak_check_sheet.dart';
import 'package:linksniff/widgets/splash_loading_screen.dart';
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
      await tester.pumpWidget(const LinkSniffApp(showSplash: false));

      expect(find.text('LinkSniff'), findsOneWidget);
      expect(find.text('Paste or type a website link...'), findsOneWidget);
      expect(find.text('Pin LinkSniff to Share Sheet'), findsOneWidget);
      expect(find.text('Upgrade'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('SplashGate auto-advances quickly without requiring a button tap',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashGate(
          child: Text('Inspector Ready'),
        ),
      ),
    );

    expect(find.text('LinkSniff'), findsOneWidget);
    expect(find.text('Inspector Ready'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1150));
    await tester.pumpAndSettle();

    expect(find.text('Inspector Ready'), findsOneWidget);
  });

  testWidgets('Invalid text shows inline error instead of High Risk result card',
      (WidgetTester tester) async {
    await tester.pumpWidget(const LinkSniffApp(showSplash: false));

    await tester.enterText(find.byType(TextField), 'just some random words');
    await tester.pump();
    await tester.tap(find.byTooltip('Ask Sniffy'));
    await tester.pumpAndSettle();

    expect(find.textContaining('doesn’t look like a web link'), findsOneWidget);
    expect(find.text('High Risk — Be Careful'), findsNothing);
    expect(find.text('Open Website Anyway'), findsNothing);
  });

  testWidgets('Hides result card while online scan is in progress',
      (WidgetTester tester) async {
    final completer = Completer<DomainValidationResult>();
    final validator = _DelayedFakeValidator(completer);

    await tester.pumpWidget(
      LinkSniffApp(validator: validator, showSplash: false),
    );

    // Online Safety Check is ON by default. Enter a URL and submit.
    await tester.enterText(find.byType(TextField), 'https://example.com');
    await tester.pump();
    await tester.tap(find.byTooltip('Ask Sniffy'));
    await tester.pump();

    // Scanning card should be visible, and result card must NOT be shown yet.
    expect(find.text('Sniffy is checking this link...'), findsOneWidget);
    expect(find.text('Sniffy says: Looks safe!'), findsNothing);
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

    expect(find.text('Sniffy is checking this link...'), findsNothing);
    expect(find.text('Sniffy says: Looks safe!'), findsOneWidget);
    expect(find.text('Open Website'), findsOneWidget);
    expect(find.text('Deep Scan • Online & Local'), findsOneWidget);
  });

  testWidgets('Local check extracts URL from message and offers clean link CTA',
      (WidgetTester tester) async {
    await tester.pumpWidget(const LinkSniffApp(showSplash: false));

    // Toggle Online Safety Check OFF for local-only mode.
    await tester.tap(find.text('Online Safety Check'));
    await tester.pump();

    await tester.enterText(
      find.byType(TextField),
      'Check this out: https://example.com/page?utm_source=sms&id=42!',
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Ask Sniffy'));
    await tester.pumpAndSettle();

    expect(find.text('Sniffy says: Looks safe!'), findsOneWidget);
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

    await tester.pumpWidget(const LinkSniffApp(showSplash: false));

    // Toggle Online Safety Check OFF so test runs deterministically offline.
    await tester.tap(find.text('Online Safety Check'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'https://example.com');
    await tester.pump();
    await tester.tap(find.byTooltip('Ask Sniffy'));
    await tester.pumpAndSettle();

    expect(find.text('New check'), findsOneWidget);
    expect(find.byTooltip('How it works'), findsOneWidget);
    expect(find.byTooltip('Share LinkSniff'), findsOneWidget);
    expect(find.byTooltip('Share result with a friend'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Result card share icon invokes shareApp with sniff summary',
      (WidgetTester tester) async {
    const channel = MethodChannel('linksniff/share');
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

    await tester.pumpWidget(const LinkSniffApp(showSplash: false));

    // Toggle Online Safety Check OFF so test runs deterministically offline.
    await tester.tap(find.text('Online Safety Check'));
    await tester.pump();

    await tester.enterText(
      find.byType(TextField),
      'https://example.com/?utm_source=test',
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Ask Sniffy'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Share result with a friend'));
    await tester.pumpAndSettle();

    expect(shareCalls, hasLength(1));
    final args = shareCalls.single as Map<dynamic, dynamic>;
    expect(
      args['text'],
      contains('Sniffy checked this link with LinkSniff and it looks safe:'),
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
    expect(
      DomainValidator.extractUrl(
        '“AusPost: Your parcel is on hold. Pay \$2.99 redelivery fee at auspost-parcel-redelivery.example”',
      ),
      'auspost-parcel-redelivery.example',
    );
    expect(
      DomainValidator.extractUrl(
        'Your parcel is on hold.Pay fee at auspost-check.top/pay!',
      ),
      'auspost-check.top/pay',
    );
    expect(
      DomainValidator.extractUrl(
        'Email support@auspost.com.au or tap https://fake-parcel.xyz/now”',
      ),
      'https://fake-parcel.xyz/now',
    );
    expect(
      DomainValidator.extractUrl(
        'Contact help@bank.com.au for info.',
      ),
      isNull,
    );
    expect(
      DomainValidator.extractUrl(
        '[AUPOST Track Packages] Your package has arrived at the warehouse and cannot be delivered due to incomplete address information. Please confirm your address in the link within 24 hours.\n\nhttps://ausposthub.click/Audtlok\n\n(Please reply to Y, then exit the SMS, open the SMS activation link again, or copy the link to Safari browser and open it)',
      ),
      'https://ausposthub.click/Audtlok',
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

  testWidgets('OnboardingFlowPage walks through all 3 Sniffy screens cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var continuedFree = false;
    SubscriptionPlan? selectedPlan;
    final demoTrigger = ValueNotifier<int>(0);
    addTearDown(demoTrigger.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlowPage(
          demoScanTrigger: demoTrigger,
          onContinueFree: () => continuedFree = true,
          onStartTrial: (plan) => selectedPlan = plan,
          onOpenShareSheetToPin: (_) async => false,
        ),
      ),
    );

    // Screen 1: Meet Sniffy + No VPN / No SMS / No account trust strip
    expect(find.text('Meet Sniffy, your scam sniffer.'), findsOneWidget);
    expect(
      find.text('No VPN · No SMS reading · No account required'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try a Demo Scam Scan'));
    await tester.pumpAndSettle();

    // Screen 2: Instant 1-tap AusPost demo scam scan -> straight to Paywall
    expect(find.text('See Sniffy catch a scam in 1 tap.'), findsOneWidget);
    await tester.tap(find.text('Sniff This Fake Text'));
    await tester.pump();
    expect(find.text('Sniffy is checking this link...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('Sniffy caught a scam!'), findsOneWidget);
    await tester.tap(find.text('Put Sniffy on Duty'));
    await tester.pumpAndSettle();

    // Screen 3: Soft paywall (no blocking Share Sheet step!)
    expect(
      find.text('Keep Sniffy ready for when you need him.'),
      findsOneWidget,
    );
    expect(
      find.text('No VPN · No SMS reading · No account required'),
      findsOneWidget,
    );
    expect(find.text('Both Pro plans include:'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('\$34.99/yr AUD'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('\$34.99/yr AUD'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Sniffy Personal'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('\$19.99/yr AUD'), findsOneWidget);

    await tester.tap(find.text('Sniffy Personal'));
    await tester.pump();
    await tester.tap(find.text('Get Sniffy Personal — \$19.99/yr AUD'));
    await tester.pump();
    expect(selectedPlan, SubscriptionPlan.personal);

    await tester.tap(find.text('Continue with Free Plan (5 sniffs/mo)'));
    await tester.pump();
    expect(continuedFree, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Copied link banner appears without reading clipboard until tapped',
      (WidgetTester tester) async {
    const channel = MethodChannel('linksniff/share');
    var readCount = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          readCount++;
          return <String, dynamic>{'text': 'https://example.com'};
        }
        return null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'hasClipboardUrl':
            return true;
          case 'getClipboardText':
            readCount++;
            return 'https://example.com';
          case 'getHasSeenOnboarding':
            return true;
          case 'getOnlineCheckEnabled':
            return false;
          default:
            return null;
        }
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });

    await tester.pumpWidget(const LinkSniffApp(showSplash: false));
    await tester.pumpAndSettle();

    expect(find.text('You copied a link'), findsOneWidget);
    expect(readCount, 0);

    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(readCount, 1);
    expect(find.text('Sniffy says: Looks safe!'), findsOneWidget);
  });

  testWidgets('Paste & Check extracts URL from full multi-line AUPOST SMS',
      (WidgetTester tester) async {
    const channel = MethodChannel('linksniff/share');
    const sms =
        '[AUPOST Track Packages] Your package has arrived at the warehouse and cannot be delivered due to incomplete address information. Please confirm your address in the link within 24 hours.\n\nhttps://ausposthub.click/Audtlok\n\n(Please reply to Y, then exit the SMS, open the SMS activation link again, or copy the link to Safari browser and open it)';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': sms};
        }
        return null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        switch (call.method) {
          case 'getHasSeenOnboarding':
            return true;
          case 'getOnlineCheckEnabled':
            return false;
          default:
            return null;
        }
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });

    await tester.pumpWidget(const LinkSniffApp(showSplash: false));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Paste & Check'));
    await tester.pumpAndSettle();

    expect(find.text('https://ausposthub.click/Audtlok'), findsOneWidget);
    expect(find.text('High Risk — Be Careful'), findsOneWidget);
  });

  testWidgets(
    'Safety & Breach Checkup shows Australian help and expandable first-aid steps',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const LinkSniffApp(showSplash: false));

      await tester.scrollUntilVisible(
        find.text('Already clicked a bad link?'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Already clicked a bad link?'));
      await tester.pumpAndSettle();
      expect(find.text('Already clicked a bad link?'), findsOneWidget);
      await tester.tap(find.text('Already clicked a bad link?'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('call your bank using the number on the back'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('IDCARE'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Scamwatch (ACCC)'), findsOneWidget);
      expect(find.text('IDCARE'), findsOneWidget);
    },
  );

  testWidgets(
    'Smart pin banner shows on iOS home screen and hides after share scan',
    (WidgetTester tester) async {
      const channel = MethodChannel('linksniff/share');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          switch (call.method) {
            case 'getShareSheetPinned':
            case 'getHasUsedShareSheet':
            case 'getPinBannerDismissed':
              return false;
            case 'getHasSeenOnboarding':
              return true;
            default:
              return null;
          }
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        );
      });

      await tester.pumpWidget(
        const MaterialApp(home: LinkInspectorPage()),
      );
      await tester.pumpAndSettle();

      const bannerText =
          'Tip: Pin Sniffy to your Share Sheet for 1-tap checks →';
      expect(find.text(bannerText), findsOneWidget);

      // Toggle online check off so the simulated share scan finishes deterministically offline.
      await tester.tap(find.text('Online Safety Check'));
      await tester.pump();

      // Simulate first Share Sheet scan arriving from native iOS.
      final messenger = tester.binding.defaultBinaryMessenger;
      await messenger.handlePlatformMessage(
        'linksniff/share',
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('onSharedUrl', 'https://example.com'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();

      expect(find.text(bannerText), findsNothing);
      expect(find.text('Sniffy says: Looks safe!'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Pro entitlement bypasses free monthly limit and shows PRO badge',
    (WidgetTester tester) async {
      const shareChannel = MethodChannel('linksniff/share');
      const tipsChannel = MethodChannel('linksniff/tips');

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        shareChannel,
        (call) async {
          switch (call.method) {
            case 'getFreeOnlineChecksUsed':
              return 5;
            case 'getOnlineCheckEnabled':
              return true;
            case 'getHasSeenOnboarding':
              return true;
            default:
              return null;
          }
        },
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        tipsChannel,
        (call) async {
          switch (call.method) {
            case 'getProStatus':
              return <String, dynamic>{
                'isPro': true,
                'planId': 'com.app.linksniff.pro.family',
              };
            case 'loadProProducts':
              return <Map<String, String>>[];
            default:
              return null;
          }
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          shareChannel,
          null,
        );
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          tipsChannel,
          null,
        );
      });

      final completer = Completer<DomainValidationResult>();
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

      await tester.pumpWidget(
        LinkSniffApp(
          validator: _DelayedFakeValidator(completer),
          showSplash: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PRO'), findsWidgets);
      expect(find.text('Unlimited deep safety scans active • No VPN'),
          findsOneWidget);

      await tester.enterText(find.byType(TextField), 'https://example.com');
      await tester.pump();
      await tester.tap(find.byTooltip('Ask Sniffy'));
      await tester.pumpAndSettle();

      expect(find.text('Sniffy says: Looks safe!'), findsOneWidget);
      expect(find.text('Deep Scan • Online & Local'), findsOneWidget);
    },
  );

  test('PasswordLeakChecker.sha1Hex matches standard RFC 3174 vectors', () {
    expect(
      PasswordLeakChecker.sha1Hex(''),
      'DA39A3EE5E6B4B0D3255BFEF95601890AFD80709',
    );
    expect(
      PasswordLeakChecker.sha1Hex('abc'),
      'A9993E364706816ABA3E25717850C26C9CD0D89D',
    );
    expect(
      PasswordLeakChecker.sha1Hex('password'),
      '5BAA61E4C9B93F3F0682250B6CF8331B7EE68FD8',
    );
  });

  test('PasswordLeakChecker uses k-anonymity prefix only and Add-Padding header',
      () async {
    Uri? requestedUri;
    Map<String, String>? requestedHeaders;

    final mockClient = MockClient((request) async {
      requestedUri = request.url;
      requestedHeaders = request.headers;
      return http.Response(
        '1E4C9B93F3F0682250B6CF8331B7EE68FD8:9545824\r\n'
        'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA:0\r\n',
        200,
      );
    });

    final checker = PasswordLeakChecker(client: mockClient);
    final leaked = await checker.check('password');

    expect(
      requestedUri.toString(),
      'https://api.pwnedpasswords.com/range/5BAA6',
    );
    expect(requestedUri?.path, '/range/5BAA6');
    expect(requestedUri?.path, isNot(contains('password')));
    expect(requestedUri?.query, isEmpty);
    expect(
      requestedUri.toString(),
      isNot(contains('1E4C9B93F3F0682250B6CF8331B7EE68FD8')),
    );
    expect(requestedHeaders?['Add-Padding'], 'true');
    expect(leaked.isCompromised, isTrue);
    expect(leaked.exposureCount, 9545824);
    expect(leaked.hashPrefix, '5BAA6');

    final safeMock = MockClient((request) async {
      // Simulate padded 0-count match for a clean password.
      final full = PasswordLeakChecker.sha1Hex('very-unique-passphrase-!99');
      return http.Response('${full.substring(5)}:0\r\n', 200);
    });
    final safeResult =
        await PasswordLeakChecker(client: safeMock).check('very-unique-passphrase-!99');
    expect(safeResult.isCompromised, isFalse);
    expect(safeResult.exposureCount, 0);
  });

  testWidgets('PasswordLeakCheckSheet checks privately and displays leak verdict',
      (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        '1E4C9B93F3F0682250B6CF8331B7EE68FD8:12345\r\n',
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PasswordLeakCheckSheet(
            checker: PasswordLeakChecker(client: mockClient),
          ),
        ),
      ),
    );

    expect(find.text('Private Password Check'), findsOneWidget);
    expect(
      find.textContaining('Your password never leaves your phone.'),
      findsOneWidget,
    );

    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.obscureText, isTrue);

    await tester.enterText(find.byType(TextField), 'password');
    await tester.tap(find.text('Check Password Safely'));
    await tester.pumpAndSettle();

    expect(find.text('This password has been leaked'), findsOneWidget);
    expect(find.textContaining('12,345 times'), findsOneWidget);
    expect(find.textContaining('Only code prefix 5BAA6…'), findsOneWidget);
  });

  testWidgets('BreachAlertsSheet shows Pro upsell for free users and OTP flow for Pro',
      (WidgetTester tester) async {
    var upgraded = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BreachAlertsSheet(
            isPro: false,
            onUpgradeTap: () => upgraded = true,
          ),
        ),
      ),
    );
    expect(find.text('Sniffy Pro Feature'), findsOneWidget);
    await tester.tap(find.text('Upgrade to Pro'));
    expect(upgraded, isTrue);

    final mockClient = MockClient((request) async {
      if (request.url.path == '/monitor/list') {
        return http.Response('{"items":[]}', 200);
      }
      if (request.url.path == '/monitor/start') {
        return http.Response(
          '{"monitorId":"m1","maskedLabel":"m***@example.com","otpChannel":"dev","delivered":true}',
          200,
        );
      }
      if (request.url.path == '/monitor/verify') {
        return http.Response(
          '{"id":"m1","kind":"email","maskedLabel":"m***@example.com","verified":true,"breaches":["SampleDemoBreach2024"],"lastCheckedAt":"2026-12-29T00:00:00Z"}',
          200,
        );
      }
      return http.Response('{"deleted":true}', 200);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BreachAlertsSheet(
            isPro: true,
            onUpgradeTap: () {},
            service: BreachMonitorService(
              client: mockClient,
              baseUrl: 'https://monitor.test',
              deviceId: 'device123456',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'mom@example.com');
    await tester.tap(find.text('Verify & Monitor'));
    await tester.pumpAndSettle();

    expect(find.textContaining('m***@example.com'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Confirm Code'));
    await tester.pumpAndSettle();

    expect(find.textContaining('SampleDemoBreach2024'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
  });

  test('HibpTestBreachMonitorService calls free HIBP test endpoint and simulates phone',
      () async {
    Uri? lastUri;
    Map<String, String>? lastHeaders;

    final mockClient = MockClient((request) async {
      lastUri = request.url;
      lastHeaders = request.headers;
      return http.Response('[{"Name":"Adobe"},{"Name":"Apollo"}]', 200);
    });

    final service = HibpTestBreachMonitorService(client: mockClient);

    final emailChallenge = await service.startOtp(
      kind: MonitoredKind.email,
      value: 'account-exists@hibp-integration-tests.com',
    );
    final emailItem = await service.verifyOtp(
      monitorId: emailChallenge.monitorId,
      code: HibpTestBreachMonitorService.testOtpCode,
    );

    expect(
      lastUri.toString(),
      contains('account-exists%40hibp-integration-tests.com'),
    );
    expect(lastHeaders?['hibp-api-key'], '00000000000000000000000000000000');
    expect(emailItem.breaches, ['Adobe', 'Apollo']);

    final phoneChallenge = await service.startOtp(
      kind: MonitoredKind.phone,
      value: '0412 345 678',
    );
    final phoneItem = await service.verifyOtp(
      monitorId: phoneChallenge.monitorId,
      code: HibpTestBreachMonitorService.testOtpCode,
    );
    expect(phoneItem.maskedLabel, '•••• 678');
    expect(phoneItem.breaches, ['[Simulated] DemoPhoneLeak2024']);
  });

  testWidgets('BreachAlertsSheet enforces Personal 1-item cap in test mode',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = HibpTestBreachMonitorService(
      client: MockClient(
        (_) async => http.Response('[{"Name":"TestBreach"}]', 200),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BreachAlertsSheet(
            isPro: true,
            maxMonitoredItems: 1,
            planLabel: 'Sniffy Personal',
            isTestMode: true,
            service: service,
            onUpgradeTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TEST MODE'), findsOneWidget);
    expect(find.text('Monitored on this phone (0/1 · Sniffy Personal)'),
        findsOneWidget);

    await tester.tap(find.text('account-exists@hibp-integration-tests.com'));
    await tester.pump();
    await tester.ensureVisible(find.text('Verify & Monitor'));
    await tester.tap(find.text('Verify & Monitor'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '123456');
    await tester.ensureVisible(find.text('Confirm Code'));
    await tester.tap(find.text('Confirm Code'));
    await tester.pumpAndSettle();

    expect(find.text('Monitored on this phone (1/1 · Sniffy Personal)'),
        findsOneWidget);

    // Try adding a second entry on Personal plan -> should show upgrade message.
    await tester.enterText(
      find.byType(TextField),
      'multiple-breaches@hibp-integration-tests.com',
    );
    await tester.ensureVisible(find.text('Verify & Monitor'));
    await tester.tap(find.text('Verify & Monitor'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Personal plan limit reached (1/1)'),
      findsOneWidget,
    );
  });
}
