import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/local_secrets.dart';

enum RiskLevel { safe, caution, high }

class DomainValidationResult {
  const DomainValidationResult({
    required this.originalUrl,
    required this.finalUrl,
    required this.domain,
    required this.riskLevel,
    required this.warnings,
    required this.redirectChain,
    this.networkError,
    this.onlineCheckUsed = false,
    this.domainRegisteredAt,
    this.aiExplanation,
    this.certificateValid,
    this.urlhausChecked = false,
    this.cleanedUrl,
  });

  final String originalUrl;
  final String finalUrl;
  final String domain;
  final RiskLevel riskLevel;
  final List<String> warnings;
  final List<String> redirectChain;
  final String? networkError;
  final bool onlineCheckUsed;
  final DateTime? domainRegisteredAt;
  final String? aiExplanation;
  final bool? certificateValid;
  final bool urlhausChecked;
  final String? cleanedUrl;

  bool get isSafe => riskLevel == RiskLevel.safe;
}

class DomainValidator {
  static const _webRiskApiKey = String.fromEnvironment(
    'WEB_RISK_API_KEY',
    defaultValue: localWebRiskApiKey,
  );
  static const _webRiskProxyUrl = String.fromEnvironment('WEB_RISK_PROXY_URL');
  static const _geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: localGeminiApiKey,
  );
  static const _geminiProxyUrl = String.fromEnvironment('GEMINI_PROXY_URL');
  static const _urlhausAuthKey = String.fromEnvironment(
    'URLHAUS_AUTH_KEY',
    defaultValue: localUrlhausAuthKey,
  );
  static const _urlhausProxyUrl = String.fromEnvironment('URLHAUS_PROXY_URL');

  static const _enableGeminiSummary = false;

  bool get isOnlineConfigured =>
      _webRiskApiKey.isNotEmpty || _webRiskProxyUrl.isNotEmpty;

  bool get isGeminiConfigured =>
      _enableGeminiSummary &&
      (_geminiApiKey.replaceAll('"', '').trim().isNotEmpty ||
          _geminiProxyUrl.trim().isNotEmpty);

  static const _highRiskTlds = {
    'zip',
    'mov',
    'tk',
    'ml',
    'ga',
    'cf',
    'gq',
    'top',
    'xyz',
    'click',
    'work',
  };

  static final _ipv4Regex = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

  DomainValidationResult validateLocal(String rawInput) {
    final trimmed = rawInput.trim();
    final parsed = _parseUri(trimmed);
    if (parsed == null || parsed.host.isEmpty) {
      return DomainValidationResult(
        originalUrl: trimmed,
        finalUrl: trimmed,
        domain: '',
        riskLevel: RiskLevel.high,
        warnings: const ['Not a valid HTTP/HTTPS URL.'],
        redirectChain: const [],
      );
    }

    return _evaluateUri(
      originalUrl: trimmed,
      finalUri: parsed,
      redirectChain: [parsed.toString()],
      networkError: null,
    );
  }

  Future<DomainValidationResult> validate(
    String rawInput, {
    bool checkOnline = false,
  }) async {
    final trimmed = rawInput.trim();
    if (!checkOnline) {
      return validateLocal(trimmed);
    }

    final parsed = _parseUri(trimmed);
    if (parsed == null || parsed.host.isEmpty) {
      return validateLocal(trimmed);
    }

    var currentUri = parsed;
    final redirectChain = <String>[currentUri.toString()];
    String? nonWebWarning;
    String? networkError;

    final stopwatch = Stopwatch()..start();
    const totalBudget = Duration(seconds: 4);
    const hopTimeout = Duration(seconds: 2);

    final client = http.Client();
    try {
      for (var i = 0; i < 5; i++) {
        final remaining = totalBudget - stopwatch.elapsed;
        if (remaining <= Duration.zero) {
          networkError = 'Timed out while checking redirects.';
          break;
        }
        final timeout = remaining < hopTimeout ? remaining : hopTimeout;

        final request = http.Request('HEAD', currentUri)
          ..followRedirects = false;
        var streamed = await client.send(request).timeout(timeout);

        if (streamed.statusCode == 405 || streamed.statusCode == 501) {
          await streamed.stream.drain<void>();
          final getRemaining = totalBudget - stopwatch.elapsed;
          if (getRemaining <= Duration.zero) {
            networkError = 'Timed out while checking redirects.';
            break;
          }
          final getRequest = http.Request('GET', currentUri)
            ..followRedirects = false;
          streamed = await client.send(getRequest).timeout(
                getRemaining < hopTimeout ? getRemaining : hopTimeout,
              );
        }

        final location = streamed.headers['location'];
        final status = streamed.statusCode;
        await streamed.stream.drain<void>();

        if (status >= 300 &&
            status < 400 &&
            location != null &&
            location.isNotEmpty) {
          final nextUri = currentUri.resolve(location);
          if (nextUri.scheme != 'http' && nextUri.scheme != 'https') {
            nonWebWarning = 'Redirects to non-web scheme: ${nextUri.scheme}';
            break;
          }
          currentUri = nextUri;
          redirectChain.add(currentUri.toString());
        } else {
          break;
        }
      }
    } on TimeoutException {
      networkError =
          'This website took too long to respond, so we could not follow any hidden redirects.';
    } catch (e) {
      debugPrint('[Validator] host unreachable: $e');
      networkError =
          'This website could not be reached right now — it may be offline, expired, or blocked.';
    } finally {
      client.close();
    }

    final tlsFuture = currentUri.scheme == 'https'
        ? _inspectTlsCertificate(
            currentUri.host,
            currentUri.hasPort ? currentUri.port : 443,
          )
        : Future.value((valid: null as bool?, warning: null as String?));

    var webRiskThreats = const <String>[];
    DateTime? domainRegisteredAt;
    var onlineCheckUsed = false;
    var urlhausChecked = false;
    String? urlhausThreat;

    if (checkOnline) {
      final webRiskFuture = _checkWebRisk(currentUri.toString());
      final rdapFuture = _checkRdapRegistrationDate(currentUri.host);
      final urlhausFuture = _checkUrlhaus(currentUri.toString());
      final onlineResult = await webRiskFuture;
      domainRegisteredAt = await rdapFuture;
      final urlhausResult = await urlhausFuture;
      webRiskThreats = onlineResult.threats;
      urlhausChecked = urlhausResult.checked;
      urlhausThreat = urlhausResult.threat;
      if (onlineResult.error != null) {
        networkError = networkError == null
            ? onlineResult.error
            : '$networkError ${onlineResult.error}';
      } else {
        onlineCheckUsed = true;
      }
    }

    final tlsResult = await tlsFuture;

    final baseResult = _evaluateUri(
      originalUrl: trimmed,
      finalUri: currentUri,
      redirectChain: redirectChain,
      networkError: networkError,
      extraWarning: nonWebWarning,
      webRiskThreats: webRiskThreats,
      onlineCheckUsed: onlineCheckUsed,
      domainRegisteredAt: domainRegisteredAt,
      certificateValid: tlsResult.valid,
      certificateWarning: tlsResult.warning,
      urlhausChecked: urlhausChecked,
      urlhausThreat: urlhausThreat,
    );

    if (checkOnline && isGeminiConfigured && baseResult.warnings.isNotEmpty) {
      final aiExplanation = await _generatePlainEnglishExplanation(baseResult);
      if (aiExplanation != null && aiExplanation.isNotEmpty) {
        return DomainValidationResult(
          originalUrl: baseResult.originalUrl,
          finalUrl: baseResult.finalUrl,
          domain: baseResult.domain,
          riskLevel: baseResult.riskLevel,
          warnings: baseResult.warnings,
          redirectChain: baseResult.redirectChain,
          networkError: baseResult.networkError,
          onlineCheckUsed: baseResult.onlineCheckUsed,
          domainRegisteredAt: baseResult.domainRegisteredAt,
          aiExplanation: aiExplanation,
          certificateValid: baseResult.certificateValid,
          urlhausChecked: baseResult.urlhausChecked,
          cleanedUrl: baseResult.cleanedUrl,
        );
      }
    }

    return baseResult;
  }

  Future<({List<String> threats, String? error})> _checkWebRisk(
    String targetUrl,
  ) async {
    if (!isOnlineConfigured) {
      return (
        threats: const <String>[],
        error:
            'Online check skipped: set WEB_RISK_API_KEY or WEB_RISK_PROXY_URL.',
      );
    }

    final Uri endpoint;
    if (_webRiskProxyUrl.isNotEmpty) {
      final base = Uri.parse(_webRiskProxyUrl);
      endpoint = base.replace(
        queryParameters: {
          ...base.queryParameters,
          'uri': targetUrl,
        },
      );
    } else {
      final apiKey = _webRiskApiKey.replaceAll('"', '').trim();
      endpoint = Uri.https('webrisk.googleapis.com', '/v1/uris:search', {
        'uri': targetUrl,
        'threatTypes': const [
          'MALWARE',
          'SOCIAL_ENGINEERING',
          'UNWANTED_SOFTWARE',
        ],
        'key': apiKey,
      });
    }

    try {
      final response =
          await http.get(endpoint).timeout(const Duration(seconds: 3));
      debugPrint(
        '[WebRisk] url=$targetUrl status=${response.statusCode} body=${response.body}',
      );
      if (response.statusCode != 200) {
        return (
          threats: const <String>[],
          error: 'Google Web Risk check failed (HTTP ${response.statusCode}).',
        );
      }

      final body = response.body.trim();
      if (body.isEmpty || body == '{}') {
        return (threats: const <String>[], error: null);
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return (threats: const <String>[], error: null);
      }

      final threat = decoded['threat'];
      if (threat is! Map<String, dynamic>) {
        return (threats: const <String>[], error: null);
      }

      final rawTypes = threat['threatTypes'];
      if (rawTypes is! List) {
        return (threats: const <String>[], error: null);
      }

      return (
        threats: rawTypes.whereType<String>().toList(),
        error: null,
      );
    } on TimeoutException {
      debugPrint('[WebRisk] url=$targetUrl error=timeout');
      return (
        threats: const <String>[],
        error: 'Google Web Risk took too long to respond.',
      );
    } catch (e) {
      debugPrint('[WebRisk] url=$targetUrl error=$e');
      return (
        threats: const <String>[],
        error: 'Could not reach Google Web Risk right now.',
      );
    }
  }

  String _describeWebRiskThreat(String threatType) {
    return switch (threatType) {
      'SOCIAL_ENGINEERING' || 'SOCIAL_ENGINEERING_EXTENDED_COVERAGE' =>
        'Flagged by Google Web Risk as a phishing or deceptive site.',
      'MALWARE' => 'Flagged by Google Web Risk for hosting malware.',
      'UNWANTED_SOFTWARE' =>
        'Flagged by Google Web Risk for unwanted or harmful software.',
      _ => 'Flagged by Google Web Risk ($threatType).',
    };
  }

  static const _twoLevelSuffixes = {
    'com.au',
    'net.au',
    'org.au',
    'edu.au',
    'gov.au',
    'co.uk',
    'org.uk',
    'ac.uk',
    'gov.uk',
    'co.nz',
    'org.nz',
    'net.nz',
    'co.jp',
    'ne.jp',
    'or.jp',
    'com.br',
    'com.sg',
    'com.ph',
    'co.za',
    'co.in',
    'com.mx',
  };

  String? _extractRegistrableDomain(String host) {
    var normalized = host.trim().toLowerCase();
    while (normalized.endsWith('.')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (normalized.isEmpty ||
        normalized == 'localhost' ||
        _ipv4Regex.hasMatch(normalized) ||
        normalized.contains(':')) {
      return null;
    }

    final parts = normalized.split('.').where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return null;

    if (parts.length >= 3) {
      final lastTwo = '${parts[parts.length - 2]}.${parts.last}';
      if (_twoLevelSuffixes.contains(lastTwo)) {
        return parts.sublist(parts.length - 3).join('.');
      }
    }
    return parts.sublist(parts.length - 2).join('.');
  }

  Future<DateTime?> _checkRdapRegistrationDate(String host) async {
    final registrableDomain = _extractRegistrableDomain(host);
    if (registrableDomain == null) return null;

    final endpoint = Uri.https('rdap.org', '/domain/$registrableDomain');
    try {
      final response = await http.get(
        endpoint,
        headers: const {'Accept': 'application/rdap+json, application/json'},
      ).timeout(const Duration(seconds: 3));
      debugPrint(
        '[RDAP] domain=$registrableDomain status=${response.statusCode}',
      );
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;

      final events = decoded['events'];
      if (events is! List) return null;

      for (final event in events) {
        if (event is! Map<String, dynamic>) continue;
        if (event['eventAction'] == 'registration') {
          final rawDate = event['eventDate'];
          if (rawDate is String) {
            return DateTime.tryParse(rawDate)?.toUtc();
          }
        }
      }
      return null;
    } on TimeoutException {
      debugPrint('[RDAP] domain=$registrableDomain error=timeout');
      return null;
    } catch (e) {
      debugPrint('[RDAP] domain=$registrableDomain error=$e');
      return null;
    }
  }

  Future<({bool checked, String? threat})> _checkUrlhaus(
    String targetUrl,
  ) async {
    final Uri endpoint;
    final Map<String, String> headers;
    if (_urlhausProxyUrl.trim().isNotEmpty) {
      endpoint = Uri.parse(_urlhausProxyUrl.trim());
      headers = const {};
    } else {
      endpoint = Uri.https('urlhaus-api.abuse.ch', '/v1/url/');
      final authKey = _urlhausAuthKey.replaceAll('"', '').trim();
      headers = <String, String>{
        if (authKey.isNotEmpty) 'Auth-Key': authKey,
      };
    }

    try {
      final response = await http
          .post(
            endpoint,
            headers: headers,
            body: {'url': targetUrl},
          )
          .timeout(const Duration(seconds: 3));
      debugPrint(
        '[URLhaus] url=$targetUrl status=${response.statusCode}',
      );
      if (response.statusCode != 200) {
        return (checked: false, threat: null);
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return (checked: false, threat: null);
      }

      final queryStatus = decoded['query_status'];
      if (queryStatus == 'ok') {
        final threat = decoded['threat'] as String?;
        return (
          checked: true,
          threat: (threat != null && threat.isNotEmpty)
              ? threat
              : 'malware_download',
        );
      }
      if (queryStatus == 'no_results') {
        return (checked: true, threat: null);
      }
      return (checked: false, threat: null);
    } on TimeoutException {
      debugPrint('[URLhaus] url=$targetUrl error=timeout');
      return (checked: false, threat: null);
    } catch (e) {
      debugPrint('[URLhaus] url=$targetUrl error=$e');
      return (checked: false, threat: null);
    }
  }

  Future<({bool? valid, String? warning})> _inspectTlsCertificate(
    String host,
    int port,
  ) async {
    SecureSocket? socket;
    try {
      socket = await SecureSocket.connect(
        host,
        port,
        timeout: const Duration(seconds: 2),
      );
      final cert = socket.peerCertificate;
      if (cert == null) {
        return (
          valid: false,
          warning: 'Website did not provide a valid security certificate.',
        );
      }
      final now = DateTime.now();
      if (cert.endValidity.isBefore(now)) {
        return (
          valid: false,
          warning: 'Website security certificate is expired.',
        );
      }
      if (cert.startValidity.isAfter(now)) {
        return (
          valid: false,
          warning: 'Website security certificate is not valid yet.',
        );
      }
      return (valid: true, warning: null);
    } on HandshakeException {
      return (
        valid: false,
        warning:
            'Security certificate is invalid or untrusted — do not enter passwords here.',
      );
    } on TlsException {
      return (
        valid: false,
        warning:
            'Security certificate is invalid or untrusted — do not enter passwords here.',
      );
    } on TimeoutException {
      return (valid: null, warning: null);
    } catch (_) {
      return (valid: null, warning: null);
    } finally {
      socket?.destroy();
    }
  }

  static const _protectedBrands = <String, ({String label, Set<String> domains})>{
    'paypal': (label: 'PayPal', domains: {'paypal.com', 'paypal.me'}),
    'apple': (
      label: 'Apple',
      domains: {'apple.com', 'icloud.com', 'apple.co'},
    ),
    'microsoft': (
      label: 'Microsoft',
      domains: {'microsoft.com', 'live.com', 'office.com', 'outlook.com'},
    ),
    'amazon': (
      label: 'Amazon',
      domains: {'amazon.com', 'amazon.com.au', 'amzn.to'},
    ),
    'google': (
      label: 'Google',
      domains: {'google.com', 'google.com.au', 'accounts.google.com'},
    ),
    'netflix': (label: 'Netflix', domains: {'netflix.com'}),
    'facebook': (label: 'Facebook', domains: {'facebook.com', 'fb.com'}),
    'instagram': (label: 'Instagram', domains: {'instagram.com'}),
    'whatsapp': (label: 'WhatsApp', domains: {'whatsapp.com', 'wa.me'}),
    'auspost': (
      label: 'Australia Post',
      domains: {'auspost.com.au', 'auspost.co'},
    ),
    'mygov': (label: 'myGov', domains: {'my.gov.au', 'mygov.au'}),
    'commbank': (
      label: 'CommBank',
      domains: {'commbank.com.au', 'cba.com.au'},
    ),
    'westpac': (label: 'Westpac', domains: {'westpac.com.au'}),
    'medicare': (
      label: 'Medicare',
      domains: {'servicesaustralia.gov.au', 'humanservices.gov.au'},
    ),
    'centrelink': (
      label: 'Centrelink',
      domains: {'servicesaustralia.gov.au', 'humanservices.gov.au'},
    ),
    'telstra': (label: 'Telstra', domains: {'telstra.com.au', 'telstra.com'}),
    'optus': (label: 'Optus', domains: {'optus.com.au'}),
    'dhl': (label: 'DHL', domains: {'dhl.com', 'dhl.com.au'}),
    'fedex': (label: 'FedEx', domains: {'fedex.com'}),
    'nab': (label: 'NAB', domains: {'nab.com.au'}),
    'anz': (label: 'ANZ', domains: {'anz.com.au', 'anz.com'}),
    'ato': (label: 'ATO', domains: {'ato.gov.au'}),
  };

  String _normalizeLookalikes(String input) {
    return input
        .toLowerCase()
        .replaceAll('0', 'o')
        .replaceAll('1', 'l')
        .replaceAll('3', 'e')
        .replaceAll('4', 'a')
        .replaceAll('5', 's')
        .replaceAll('\$', 's')
        .replaceAll('rn', 'm')
        .replaceAll('vv', 'w');
  }

  int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    var curr = List<int>.filled(b.length + 1, 0);
    for (var i = 0; i < a.length; i++) {
      curr[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final cost = a[i] == b[j] ? 0 : 1;
        curr[j + 1] = [
          curr[j] + 1,
          prev[j + 1] + 1,
          prev[j] + cost,
        ].reduce((x, y) => x < y ? x : y);
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[b.length];
  }

  String? _detectBrandImpersonation(String host) {
    final registrable = _extractRegistrableDomain(host);
    if (registrable == null) return null;

    final tokens = host
        .toLowerCase()
        .split(RegExp(r'[.\-_]'))
        .where((t) => t.isNotEmpty)
        .toList();
    final primaryLabel = registrable.split('.').first;
    final normalizedHost = _normalizeLookalikes(host);
    final normalizedPrimary = _normalizeLookalikes(primaryLabel);

    for (final entry in _protectedBrands.entries) {
      final brand = entry.key;
      final info = entry.value;
      if (info.domains.contains(registrable)) continue;

      final matchedToken = tokens.any((t) {
        final normT = _normalizeLookalikes(t);
        if (brand.length <= 3) {
          return t == brand || normT == brand;
        }
        return t.contains(brand) || normT.contains(brand);
      });

      final matchedSubdomain = brand.length >= 5 &&
          (host.contains(brand) || normalizedHost.contains(brand));

      final matchedTypo = brand.length >= 5 &&
          (_levenshtein(primaryLabel, brand) <= 1 ||
              _levenshtein(normalizedPrimary, brand) <= 1);

      if (matchedToken || matchedSubdomain || matchedTypo) {
        final realSite = info.domains.first;
        return 'Looks like it may be pretending to be ${info.label} (real site is $realSite).';
      }
    }
    return null;
  }

  static const _redirectParamKeys = {
    'url',
    'u',
    'redirect',
    'redirect_url',
    'redirect_uri',
    'next',
    'dest',
    'destination',
    'target',
    'continue',
    'return',
    'returnurl',
    'to',
    'out',
  };

  static const _trackingParamKeys = {
    'utm_source',
    'utm_medium',
    'utm_campaign',
    'utm_term',
    'utm_content',
    'utm_id',
    'fbclid',
    'gclid',
    'dclid',
    'msclkid',
    'mc_cid',
    'mc_eid',
    'igshid',
    'si',
    'ref_src',
  };

  ({String? openRedirectWarning, String? cleanedUrl}) _inspectQueryParams(
    Uri uri,
  ) {
    if (uri.queryParametersAll.isEmpty) {
      return (openRedirectWarning: null, cleanedUrl: null);
    }

    String? openRedirectWarning;
    var removedTracking = false;
    final keptParams = <String, List<String>>{};

    for (final entry in uri.queryParametersAll.entries) {
      final lowerKey = entry.key.toLowerCase();
      if (_trackingParamKeys.contains(lowerKey)) {
        removedTracking = true;
        continue;
      }
      keptParams[entry.key] = entry.value;

      if (openRedirectWarning == null &&
          _redirectParamKeys.contains(lowerKey)) {
        for (final value in entry.value) {
          final nested = Uri.tryParse(value.trim());
          if (nested != null &&
              (nested.scheme == 'http' || nested.scheme == 'https') &&
              nested.host.isNotEmpty &&
              nested.host.toLowerCase() != uri.host.toLowerCase()) {
            openRedirectWarning =
                'Contains a hidden link inside the web address pointing to ${nested.host.toLowerCase()}.';
            break;
          }
        }
      }
    }

    String? cleanedUrl;
    if (removedTracking) {
      final cleanedUri = keptParams.isEmpty
          ? uri.replace(query: '')
          : uri.replace(queryParameters: keptParams);
      var cleanedStr = cleanedUri.toString();
      if (cleanedStr.endsWith('?')) {
        cleanedStr = cleanedStr.substring(0, cleanedStr.length - 1);
      }
      if (cleanedStr != uri.toString()) {
        cleanedUrl = cleanedStr;
      }
    }

    return (
      openRedirectWarning: openRedirectWarning,
      cleanedUrl: cleanedUrl,
    );
  }

  DomainValidationResult _evaluateUri({
    required String originalUrl,
    required Uri finalUri,
    required List<String> redirectChain,
    required String? networkError,
    String? extraWarning,
    List<String> webRiskThreats = const [],
    bool onlineCheckUsed = false,
    DateTime? domainRegisteredAt,
    bool? certificateValid,
    String? certificateWarning,
    bool urlhausChecked = false,
    String? urlhausThreat,
  }) {
    final warnings = <String>[];
    for (final threatType in webRiskThreats) {
      warnings.add(_describeWebRiskThreat(threatType));
    }
    if (urlhausThreat != null) {
      warnings.add(
        'Flagged by URLhaus ($urlhausThreat) for distributing malicious files.',
      );
    }
    if (certificateWarning != null) {
      warnings.add(certificateWarning);
    }
    if (extraWarning != null) {
      warnings.add(extraWarning);
    }

    int? domainAgeDays;
    if (domainRegisteredAt != null) {
      domainAgeDays = DateTime.now()
          .toUtc()
          .difference(domainRegisteredAt.toUtc())
          .inDays;
      if (domainAgeDays < 0) domainAgeDays = 0;

      if (domainAgeDays < 7) {
        final ageLabel = domainAgeDays == 0
            ? 'today'
            : domainAgeDays == 1
                ? '1 day ago'
                : '$domainAgeDays days ago';
        warnings.add(
          'This website was created very recently ($ageLabel) — a common sign of brand-new scam sites.',
        );
      } else if (domainAgeDays < 30) {
        warnings.add(
          'This website is fairly new (created $domainAgeDays days ago).',
        );
      }
    }

    final host = finalUri.host.toLowerCase();

    final brandWarning = _detectBrandImpersonation(host);
    if (brandWarning != null) {
      warnings.add(brandWarning);
    }

    final queryResult = _inspectQueryParams(finalUri);
    if (queryResult.openRedirectWarning != null) {
      warnings.add(queryResult.openRedirectWarning!);
    }

    if (finalUri.scheme != 'https') {
      warnings.add('Connection is not encrypted (uses HTTP instead of HTTPS).');
    }

    if (finalUri.userInfo.isNotEmpty) {
      warnings.add(
        'URL contains embedded credentials (@), a common phishing trick.',
      );
    }

    if (_ipv4Regex.hasMatch(host) || host.contains(':')) {
      warnings.add('Uses a raw IP address instead of a domain name.');
    }

    if (host.contains('xn--')) {
      warnings.add(
        'Uses Punycode (xn--), which can disguise lookalike characters.',
      );
    }

    final labels = host.split('.').where((part) => part.isNotEmpty).toList();
    if (labels.length > 4) {
      warnings.add(
        'Unusually deep subdomain structure (${labels.length} levels).',
      );
    }

    if (labels.isNotEmpty && _highRiskTlds.contains(labels.last)) {
      warnings.add(
        'Uses a frequently abused top-level domain (.${labels.last}).',
      );
    }

    if (redirectChain.length > 1) {
      warnings.add(
        'Redirected ${redirectChain.length - 1} time(s) to $host.',
      );
    }

    final isVeryNewDomain = domainAgeDays != null && domainAgeDays < 7;
    final RiskLevel riskLevel;
    if (webRiskThreats.isNotEmpty ||
        urlhausThreat != null ||
        certificateValid == false ||
        brandWarning != null ||
        isVeryNewDomain ||
        finalUri.userInfo.isNotEmpty ||
        _ipv4Regex.hasMatch(host) ||
        host.contains('xn--')) {
      riskLevel = RiskLevel.high;
    } else if (warnings.isNotEmpty) {
      riskLevel = RiskLevel.caution;
    } else {
      riskLevel = RiskLevel.safe;
    }

    return DomainValidationResult(
      originalUrl: originalUrl,
      finalUrl: finalUri.toString(),
      domain: host,
      riskLevel: riskLevel,
      warnings: warnings,
      redirectChain: redirectChain,
      networkError: networkError,
      onlineCheckUsed: onlineCheckUsed,
      domainRegisteredAt: domainRegisteredAt,
      certificateValid: certificateValid,
      urlhausChecked: urlhausChecked,
      cleanedUrl: queryResult.cleanedUrl,
    );
  }

  Future<String?> _generatePlainEnglishExplanation(
    DomainValidationResult result,
  ) async {
    final Uri endpoint;
    if (_geminiProxyUrl.trim().isNotEmpty) {
      endpoint = Uri.parse(_geminiProxyUrl.trim());
    } else {
      final apiKey = _geminiApiKey.replaceAll('"', '').trim();
      if (apiKey.isEmpty) return null;
      endpoint = Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models/gemini-3.1-flash-lite:generateContent',
        {'key': apiKey},
      );
    }

    final ageDays = result.domainRegisteredAt == null
        ? 'unknown'
        : DateTime.now()
            .toUtc()
            .difference(result.domainRegisteredAt!.toUtc())
            .inDays
            .clamp(0, 99999)
            .toString();

    final prompt = '''
You are a friendly link-safety assistant for everyday users (including teens and seniors).
In 2 short, clear sentences with zero technical jargon (avoid words like Punycode, RDAP, TLD, HTTP, or redirect), explain what this link looks like and what the user should do.
Never say a high-risk link is safe.

Link entered: ${result.originalUrl}
Final destination: ${result.finalUrl}
Website: ${result.domain}
Risk level: ${result.riskLevel.name}
Domain age in days: $ageDays
Findings: ${result.warnings.isEmpty ? 'No warning signs found' : result.warnings.join(' | ')}
''';

    try {
      final payload = jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'maxOutputTokens': 180,
        },
      });

      var response = await http
          .post(
            endpoint,
            headers: const {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 4));

      debugPrint('[Gemini] primary status=${response.statusCode}');

      if (response.statusCode == 403 &&
          _geminiProxyUrl.trim().isEmpty &&
          _geminiApiKey.replaceAll('"', '').trim().startsWith('AQ.')) {
        final expressEndpoint = Uri.https(
          'aiplatform.googleapis.com',
          '/v1/publishers/google/models/gemini-2.5-flash:generateContent',
          {'key': _geminiApiKey.replaceAll('"', '').trim()},
        );
        response = await http
            .post(
              expressEndpoint,
              headers: const {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(const Duration(seconds: 4));
        debugPrint('[Gemini] express fallback status=${response.statusCode}');
      }

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) return null;
      final first = candidates.first;
      if (first is! Map<String, dynamic>) return null;
      final content = first['content'];
      if (content is! Map<String, dynamic>) return null;
      final parts = content['parts'];
      if (parts is! List || parts.isEmpty) return null;
      final text = parts.first is Map<String, dynamic>
          ? (parts.first as Map<String, dynamic>)['text']
          : null;
      if (text is! String) return null;
      final trimmed = text.trim();
      return trimmed.isEmpty ? null : trimmed;
    } on TimeoutException {
      debugPrint('[Gemini] error=timeout');
      return null;
    } catch (e) {
      debugPrint('[Gemini] error=$e');
      return null;
    }
  }

  Uri? _parseUri(String input) {
    final withScheme = input.contains('://') ? input : 'https://$input';
    final uri = Uri.tryParse(withScheme);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri;
  }
}
