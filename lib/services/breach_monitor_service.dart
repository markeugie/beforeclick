import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

enum MonitoredKind { email, phone }

class MonitoredItem {
  const MonitoredItem({
    required this.id,
    required this.kind,
    required this.maskedLabel,
    required this.verified,
    required this.breaches,
    this.lastCheckedAt,
  });

  final String id;
  final MonitoredKind kind;
  final String maskedLabel;
  final bool verified;
  final List<String> breaches;
  final DateTime? lastCheckedAt;

  factory MonitoredItem.fromJson(Map<String, dynamic> json) {
    final rawKind = json['kind']?.toString();
    final rawBreaches = json['breaches'];
    final rawChecked = json['lastCheckedAt']?.toString();
    return MonitoredItem(
      id: json['id']?.toString() ?? '',
      kind: rawKind == 'phone' ? MonitoredKind.phone : MonitoredKind.email,
      maskedLabel: json['maskedLabel']?.toString() ?? '',
      verified: json['verified'] == true,
      breaches: rawBreaches is List
          ? rawBreaches.whereType<String>().toList(growable: false)
          : const [],
      lastCheckedAt:
          rawChecked != null ? DateTime.tryParse(rawChecked)?.toLocal() : null,
    );
  }
}

class OtpChallengeStartResult {
  const OtpChallengeStartResult({
    required this.monitorId,
    required this.maskedLabel,
    required this.otpChannel,
    required this.delivered,
  });

  final String monitorId;
  final String maskedLabel;
  final String otpChannel;
  final bool delivered;
}

class BreachMonitorException implements Exception {
  const BreachMonitorException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for the LinkSniff Breach Monitor Cloudflare Worker.
/// Keeps monitoring strictly opt-in for paid subscribers and delivers alerts
/// via push notifications (no SMS snooping, no VPN, no password required).
class BreachMonitorService {
  BreachMonitorService({
    http.Client? client,
    String? baseUrl,
    String? deviceId,
  })  : _client = client,
        _baseUrl = (baseUrl ?? _defaultBaseUrl).trim(),
        _deviceId = deviceId ?? _generateDeviceId();

  static const _defaultBaseUrl = String.fromEnvironment(
    'MONITOR_API_URL',
    defaultValue: 'https://linksniff-monitor.markeugienoleal.workers.dev',
  );

  static const _timeout = Duration(seconds: 8);

  final http.Client? _client;
  final String _baseUrl;
  final String _deviceId;

  String get deviceId => _deviceId;

  static String _generateDeviceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse(_baseUrl);
    return base.replace(
      path: '${base.path.replaceAll(RegExp(r'/$'), '')}$path',
      queryParameters: query,
    );
  }

  Future<List<MonitoredItem>> listItems() async {
    final ownsClient = _client == null;
    final client = _client ?? http.Client();
    try {
      final response = await client
          .get(_uri('/monitor/list', {'deviceId': _deviceId}))
          .timeout(_timeout);
      final body = _decodeJson(response.body);
      if (response.statusCode != 200) {
        throw BreachMonitorException(
          body['error']?.toString() ??
              'Could not load breach alerts right now.',
        );
      }
      final rawItems = body['items'];
      if (rawItems is! List) return const [];
      return rawItems
          .whereType<Map<String, dynamic>>()
          .map(MonitoredItem.fromJson)
          .toList(growable: false);
    } on BreachMonitorException {
      rethrow;
    } on TimeoutException {
      throw const BreachMonitorException(
        'Connection timed out. Please try again.',
      );
    } catch (_) {
      throw const BreachMonitorException(
        'Breach alerts service is not reachable yet. Try again shortly.',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<OtpChallengeStartResult> startOtp({
    required MonitoredKind kind,
    required String value,
    String? proReceipt,
  }) async {
    final ownsClient = _client == null;
    final client = _client ?? http.Client();
    try {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        if (proReceipt != null && proReceipt.isNotEmpty)
          'X-LinkSniff-Pro-Receipt': proReceipt,
      };
      final response = await client
          .post(
            _uri('/monitor/start'),
            headers: headers,
            body: jsonEncode({
              'deviceId': _deviceId,
              'kind': kind == MonitoredKind.phone ? 'phone' : 'email',
              'value': value.trim(),
            }),
          )
          .timeout(_timeout);
      final body = _decodeJson(response.body);
      if (response.statusCode != 200) {
        throw BreachMonitorException(
          body['error']?.toString() ??
              'Could not send verification code right now.',
        );
      }
      return OtpChallengeStartResult(
        monitorId: body['monitorId']?.toString() ?? '',
        maskedLabel: body['maskedLabel']?.toString() ?? '',
        otpChannel: body['otpChannel']?.toString() ?? 'email',
        delivered: body['delivered'] == true,
      );
    } on BreachMonitorException {
      rethrow;
    } on TimeoutException {
      throw const BreachMonitorException(
        'Connection timed out. Please try again.',
      );
    } catch (_) {
      throw const BreachMonitorException(
        'Could not reach Breach Alerts service right now.',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<MonitoredItem> verifyOtp({
    required String monitorId,
    required String code,
  }) async {
    final ownsClient = _client == null;
    final client = _client ?? http.Client();
    try {
      final response = await client
          .post(
            _uri('/monitor/verify'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'deviceId': _deviceId,
              'monitorId': monitorId,
              'code': code.trim(),
            }),
          )
          .timeout(_timeout);
      final body = _decodeJson(response.body);
      if (response.statusCode != 200) {
        throw BreachMonitorException(
          body['error']?.toString() ?? 'Could not verify that code.',
        );
      }
      return MonitoredItem.fromJson(body);
    } on BreachMonitorException {
      rethrow;
    } on TimeoutException {
      throw const BreachMonitorException(
        'Connection timed out. Please try again.',
      );
    } catch (_) {
      throw const BreachMonitorException(
        'Could not verify code right now. Please try again.',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<void> removeItem(String monitorId) async {
    final ownsClient = _client == null;
    final client = _client ?? http.Client();
    try {
      final response = await client
          .delete(_uri('/monitor/$monitorId', {'deviceId': _deviceId}))
          .timeout(_timeout);
      final body = _decodeJson(response.body);
      if (response.statusCode != 200) {
        throw BreachMonitorException(
          body['error']?.toString() ?? 'Could not remove entry right now.',
        );
      }
    } on BreachMonitorException {
      rethrow;
    } on TimeoutException {
      throw const BreachMonitorException(
        'Connection timed out. Please try again.',
      );
    } catch (_) {
      throw const BreachMonitorException(
        'Could not remove entry right now.',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  Map<String, dynamic> _decodeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }
}

/// Test-only client that lets you exercise Personal (1) and Family (5) plans
/// end-to-end without deploying the Worker or buying a paid HIBP key.
///
/// For `@hibp-integration-tests.com` emails, it calls HIBP's live free test
/// endpoint using the official public test key (`0000...0000`).
/// For any other email or AU phone number, it returns a clearly labeled
/// local simulated result so you can verify OTP, caps, and removal UI.
class HibpTestBreachMonitorService extends BreachMonitorService {
  HibpTestBreachMonitorService({
    super.client,
  })  : _testClient = client,
        super(
          baseUrl: 'https://haveibeenpwned.com',
          deviceId: 'hibp-test-device',
        );

  static const testOtpCode = '123456';
  static const _hibpTestApiKey = '00000000000000000000000000000000';
  static const _testDomain = '@hibp-integration-tests.com';

  final http.Client? _testClient;
  final List<MonitoredItem> _items = [];
  final Map<String, ({MonitoredKind kind, String value, String masked})>
      _pending = {};
  int _nextId = 1;

  String _mask(MonitoredKind kind, String raw) {
    final trimmed = raw.trim();
    if (kind == MonitoredKind.email) {
      final parts = trimmed.toLowerCase().split('@');
      if (parts.length != 2) return trimmed;
      final prefix = parts[0].isEmpty ? '' : parts[0][0];
      return '$prefix***@${parts[1]}';
    }
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length <= 3) return '•••';
    return '•••• ${digits.substring(digits.length - 3)}';
  }

  String _normalize(MonitoredKind kind, String raw) {
    final trimmed = raw.trim();
    if (kind == MonitoredKind.email) {
      final email = trimmed.toLowerCase();
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
        throw const BreachMonitorException(
          'Please enter a valid email address.',
        );
      }
      return email;
    }
    final compact = trimmed.replaceAll(RegExp(r'[\s\-()]'), '');
    if (RegExp(r'^04\d{8}$').hasMatch(compact)) {
      return '+61${compact.substring(1)}';
    }
    if (RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(compact)) {
      return compact;
    }
    throw const BreachMonitorException(
      'Please enter a valid Australian (04…) or international (+…) phone number.',
    );
  }

  @override
  Future<List<MonitoredItem>> listItems() async => List.unmodifiable(_items);

  @override
  Future<OtpChallengeStartResult> startOtp({
    required MonitoredKind kind,
    required String value,
    String? proReceipt,
  }) async {
    final normalized = _normalize(kind, value);
    final masked = _mask(kind, normalized);
    final monitorId = 'test-${_nextId++}';
    _pending[monitorId] = (kind: kind, value: normalized, masked: masked);
    return OtpChallengeStartResult(
      monitorId: monitorId,
      maskedLabel: masked,
      otpChannel: 'test',
      delivered: true,
    );
  }

  @override
  Future<MonitoredItem> verifyOtp({
    required String monitorId,
    required String code,
  }) async {
    final entry = _pending[monitorId];
    if (entry == null) {
      throw const BreachMonitorException('No pending test challenge found.');
    }
    if (code.trim() != testOtpCode) {
      throw const BreachMonitorException(
        'Test mode OTP is 123456. Please try again.',
      );
    }
    _pending.remove(monitorId);

    final breaches = await _lookupBreaches(entry.kind, entry.value);
    final item = MonitoredItem(
      id: monitorId,
      kind: entry.kind,
      maskedLabel: entry.masked,
      verified: true,
      breaches: breaches,
      lastCheckedAt: DateTime.now(),
    );
    _items.removeWhere((existing) => existing.maskedLabel == item.maskedLabel);
    _items.insert(0, item);
    return item;
  }

  @override
  Future<void> removeItem(String monitorId) async {
    _items.removeWhere((item) => item.id == monitorId);
  }

  Future<List<String>> _lookupBreaches(MonitoredKind kind, String value) async {
    if (kind == MonitoredKind.email && value.endsWith(_testDomain)) {
      final ownsClient = _testClient == null;
      final client = _testClient ?? http.Client();
      try {
        final encoded = Uri.encodeComponent(value);
        final uri = Uri.parse(
          'https://haveibeenpwned.com/api/v3/breachedaccount/$encoded?truncateResponse=true',
        );
        final response = await client.get(
          uri,
          headers: const {
            'hibp-api-key': _hibpTestApiKey,
            'User-Agent': 'LinkSniff-IntegrationTest',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 8));

        if (response.statusCode == 404) {
          return const [];
        }
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is List) {
            return decoded
                .whereType<Map<String, dynamic>>()
                .map((e) => e['Name']?.toString() ?? '')
                .where((name) => name.isNotEmpty)
                .toList(growable: false);
          }
          return const [];
        }
        throw BreachMonitorException(
          'HIBP test API returned HTTP ${response.statusCode}.',
        );
      } on BreachMonitorException {
        rethrow;
      } catch (_) {
        throw const BreachMonitorException(
          'Could not reach HIBP test API. Check your internet connection.',
        );
      } finally {
        if (ownsClient) client.close();
      }
    }

    // Non-test emails/phones cannot use HIBP's free test key; return clear demo data.
    if (kind == MonitoredKind.phone) {
      return value.endsWith('678')
          ? const ['[Simulated] DemoPhoneLeak2024']
          : const [];
    }
    if (value.contains('leaked') || value.contains('test')) {
      return const ['[Simulated] DemoEmailLeak2024'];
    }
    return const [];
  }
}
