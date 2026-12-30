import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/local_secrets.dart';

void _debugLog(String message) {
  if (kDebugMode) {
    debugPrint(message);
  }
}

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
    this.onlineCheckRequested = false,
    this.domainRegisteredAt,
    this.aiExplanation,
    this.certificateValid,
    this.urlhausChecked = false,
    this.cleanedUrl,
    this.registrableDomain,
    this.structureIssuesFound = false,
    this.webRiskFlagged = false,
  });

  final String originalUrl;
  final String finalUrl;
  final String domain;
  final RiskLevel riskLevel;
  final List<String> warnings;
  final List<String> redirectChain;
  final String? networkError;
  final bool onlineCheckUsed;
  final bool onlineCheckRequested;
  final DateTime? domainRegisteredAt;
  final String? aiExplanation;
  final bool? certificateValid;
  final bool urlhausChecked;
  final String? cleanedUrl;
  final String? registrableDomain;
  final bool structureIssuesFound;
  final bool webRiskFlagged;

  bool get isSafe => riskLevel == RiskLevel.safe;

  DomainValidationResult copyWith({
    String? aiExplanation,
  }) {
    return DomainValidationResult(
      originalUrl: originalUrl,
      finalUrl: finalUrl,
      domain: domain,
      riskLevel: riskLevel,
      warnings: warnings,
      redirectChain: redirectChain,
      networkError: networkError,
      onlineCheckUsed: onlineCheckUsed,
      onlineCheckRequested: onlineCheckRequested,
      domainRegisteredAt: domainRegisteredAt,
      aiExplanation: aiExplanation ?? this.aiExplanation,
      certificateValid: certificateValid,
      urlhausChecked: urlhausChecked,
      cleanedUrl: cleanedUrl,
      registrableDomain: registrableDomain,
      structureIssuesFound: structureIssuesFound,
      webRiskFlagged: webRiskFlagged,
    );
  }
}

class DomainValidator {
  static const _webRiskApiKey = String.fromEnvironment(
    'WEB_RISK_API_KEY',
    defaultValue: localWebRiskApiKey,
  );
      static const _webRiskProxyUrl = String.fromEnvironment(
    'WEB_RISK_PROXY_URL',
    defaultValue: 'https://linksniff-api.markeugienoleal.workers.dev/webrisk',
  );


  static const _geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: localGeminiApiKey,
  );
  static const _geminiProxyUrl = String.fromEnvironment('GEMINI_PROXY_URL');
  static const _urlhausAuthKey = String.fromEnvironment(
    'URLHAUS_AUTH_KEY',
    defaultValue: localUrlhausAuthKey,
  );
    static const _urlhausProxyUrl = String.fromEnvironment(
    'URLHAUS_PROXY_URL',
    defaultValue: 'https://linksniff-api.markeugienoleal.workers.dev/urlhaus',
  );
  static const _expandProxyUrl = String.fromEnvironment(
    'EXPAND_PROXY_URL',
    defaultValue: 'https://linksniff-monitor.markeugienoleal.workers.dev/expand',
  );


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
  static final _httpUrlExtractRegex = RegExp(
    r'''https?://[^\s<>"{}|\\^`\[\]\u201C\u201D\u2018\u2019]+''',
    caseSensitive: false,
  );
  static final _bareDomainExtractRegex = RegExp(
    r'(?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(?:/[^\s<>"\u201C\u201D\u2018\u2019]*)?',
  );
  static final _commonLinkTlds = <String>{
    'com', 'net', 'org', 'gov', 'edu', 'info', 'biz', 'co', 'io', 'me', 'app',
    'au', 'uk', 'nz', 'us', 'ca', 'de', 'fr', 'jp', 'sg', 'ph', 'in', 'za',
    'top', 'xyz', 'click', 'work', 'zip', 'mov', 'link', 'live', 'online',
    'site', 'shop', 'store', 'club', 'tech', 'page', 'ly', 'gd', 'gl', 'to',
    'cc', 'tk', 'ml', 'ga', 'cf', 'gq', 'vip', 'icu', 'buzz', 'rest', 'cfd',
    'sbs', 'cyou', 'pro', 'dev', 'ai', 'tv', 'ws', 'gg', 'is', 'be', 'it',
    'nl', 'es', 'ru', 'cn', 'br', 'mx', 'id', 'my', 'th', 'vn', 'hk', 'tw',
    'example',
  };

  /// Extracts the first URL or domain-like link from [rawInput] (e.g. a pasted SMS).
  static String? extractUrl(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    final httpMatch = _httpUrlExtractRegex.firstMatch(trimmed);
    if (httpMatch != null) {
      return _stripTrailingPunctuation(httpMatch.group(0)!);
    }

    if (!trimmed.contains(RegExp(r'\s'))) {
      final candidate = _stripTrailingPunctuation(trimmed);
      final parsed = _parseStaticUri(candidate);
      if (parsed != null &&
          _hasValidHost(parsed.host) &&
          !candidate.contains('@')) {
        return candidate;
      }
      return null;
    }

    String? bestCandidate;
    var bestScore = -1;

    for (final match in _bareDomainExtractRegex.allMatches(trimmed)) {
      // Skip email domain parts (e.g. "support@auspost.com.au").
      if (match.start > 0 && trimmed[match.start - 1] == '@') continue;

      final candidate = _stripTrailingPunctuation(match.group(0)!);
      final parsed = _parseStaticUri(candidate);
      if (parsed == null || !_hasValidHost(parsed.host)) continue;

      final labels = parsed.host.split('.');
      if (labels.length < 2) continue;
      final tld = labels.last.toLowerCase();

      // Skip raw sentence merges like "hold.Pay" or "today.Click" unless they have a path.
      final rawHostPortion = candidate.split('/').first;
      final rawTld = rawHostPortion.split('.').last;
      final hasPath = candidate.contains('/');
      final startsWithWww = rawHostPortion.toLowerCase().startsWith('www.');
      final tldLooksLikeWord =
          rawTld.length >= 2 && rawTld[0] == rawTld[0].toUpperCase() && rawTld != rawTld.toUpperCase();
      if (tldLooksLikeWord && !hasPath && !startsWithWww) continue;

      // Require either a path, www., or a recognizable TLD to avoid "e.g" / "Mr.Smith".
      final isKnownTld = _commonLinkTlds.contains(tld);
      if (!hasPath && !startsWithWww && !isKnownTld) continue;

      var score = 0;
      if (startsWithWww) score += 3;
      if (hasPath) score += 3;
      if (isKnownTld) score += 2;
      if (labels.length >= 3) score += 1;
      if (rawTld == rawTld.toLowerCase()) score += 1;

      if (score > bestScore) {
        bestScore = score;
        bestCandidate = candidate;
      }
    }

    return bestCandidate;
  }

  static String _stripTrailingPunctuation(String value) {
    var result = value;
    while (result.isNotEmpty) {
      final last = result[result.length - 1];
      if ('.,;:!?\'"\u201C\u201D\u2018\u2019<>[]{}»'.contains(last)) {
        result = result.substring(0, result.length - 1);
      } else if (last == ')' &&
          '('.allMatches(result).length < ')'.allMatches(result).length) {
        result = result.substring(0, result.length - 1);
      } else {
        break;
      }
    }
    return result;
  }

  static bool _hasValidHost(String host) {
    final lower = host.trim().toLowerCase();
    if (lower.isEmpty) return false;
    return lower.contains('.') ||
        lower == 'localhost' ||
        _ipv4Regex.hasMatch(lower) ||
        lower.contains(':');
  }

  static Uri? _parseStaticUri(String input) {
    if (input.contains(RegExp(r'\s'))) return null;
    final withScheme = input.contains('://') ? input : 'https://$input';
    final uri = Uri.tryParse(withScheme);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri;
  }

  DomainValidationResult validateLocal(String rawInput) {
    final trimmed = rawInput.trim();
    final extracted = extractUrl(trimmed) ?? trimmed;
    final parsed = _parseUri(extracted);
    if (parsed == null || !_hasValidHost(parsed.host)) {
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
      originalUrl: extracted,
      finalUri: parsed,
      redirectChain: [parsed.toString()],
      networkError: null,
    );
  }

  static const _knownShortenerHosts = {
    'bit.ly',
    'tinyurl.com',
    't.co',
    'rb.gy',
    'is.gd',
    'v.gd',
    'cutt.ly',
    'goo.gl',
    'ow.ly',
    'shorturl.at',
    'buff.ly',
    'rebrand.ly',
    'tiny.cc',
    't.ly',
    'lnkd.in',
    'trib.al',
  };

  Future<
      ({
        Uri finalUri,
        List<String> redirectChain,
        String? nonWebWarning,
        bool blockedPrivateTarget,
      })?> _expandShortenerViaProxy(Uri initialUri) async {
    final proxyUrl = _expandProxyUrl.trim();
    if (proxyUrl.isEmpty) return null;
    try {
      final response = await http
          .post(
            Uri.parse(proxyUrl),
            headers: const {
              'Content-Type': 'application/json',
              'User-Agent': 'LinkSniff-App/1.0',
            },
            body: jsonEncode({'url': initialUri.toString()}),
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) return null;
      final finalStr = body['finalUrl']?.toString() ?? initialUri.toString();
      final finalUri = Uri.tryParse(finalStr) ?? initialUri;
      final rawChain = body['redirectChain'];
      final chain = rawChain is List
          ? rawChain.map((e) => e.toString()).toList()
          : <String>[initialUri.toString()];
      return (
        finalUri: finalUri,
        redirectChain: chain.isEmpty ? [initialUri.toString()] : chain,
        nonWebWarning: body['nonWebWarning']?.toString(),
        blockedPrivateTarget: body['blockedPrivateTarget'] == true,
      );
    } catch (e) {
      _debugLog('[ExpandProxy] error=$e');
      return null;
    }
  }

  bool _isKnownShortenerHost(String host) {
    final normalized = host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    return _knownShortenerHosts.contains(normalized);
  }

  Future<DomainValidationResult> validate(
    String rawInput, {
    bool checkOnline = false,
  }) async {
    final trimmed = rawInput.trim();
    if (!checkOnline) {
      return validateLocal(trimmed);
    }

    final extracted = extractUrl(trimmed) ?? trimmed;
    final parsed = _parseUri(extracted);
    if (parsed == null || !_hasValidHost(parsed.host)) {
      return validateLocal(trimmed);
    }

    // Run local heuristics before opening any direct socket to the target host.
    final localPrecheck = _evaluateUri(
      originalUrl: extracted,
      finalUri: parsed,
      redirectChain: [parsed.toString()],
      networkError: null,
    );
    final isHighRiskLocal = localPrecheck.riskLevel == RiskLevel.high;
    final shouldProbeRedirects =
        !isHighRiskLocal && _isKnownShortenerHost(parsed.host);

    var currentUri = parsed;
    final redirectChain = <String>[currentUri.toString()];
    String? nonWebWarning;
    String? networkError;
    String? hopCertificateWarning;
    bool? hopCertificateValid;
    var blockedPrivateTarget = await _isPrivateOrLocalTarget(currentUri.host);

    if (shouldProbeRedirects && !blockedPrivateTarget) {
      // Expand known shorteners remotely via Cloudflare Worker so the user's
      // phone IP is never exposed to the destination or attacker server.
      final proxyExpanded = await _expandShortenerViaProxy(currentUri);
      if (proxyExpanded != null) {
        currentUri = proxyExpanded.finalUri;
        redirectChain
          ..clear()
          ..addAll(proxyExpanded.redirectChain);
        nonWebWarning = proxyExpanded.nonWebWarning;
        blockedPrivateTarget = proxyExpanded.blockedPrivateTarget;
      } else {
        networkError =
            'Could not expand this shortened link safely right now. Check carefully before opening.';
      }
    }

    final downgradedFromHttps =
        parsed.scheme == 'https' && currentUri.scheme != 'https';

    // Never open a direct TLS socket to a host already flagged high-risk locally.
    final tlsFuture = (currentUri.scheme == 'https' &&
            !blockedPrivateTarget &&
            !isHighRiskLocal &&
            hopCertificateValid != false)
        ? _inspectTlsCertificate(
            currentUri.host,
            currentUri.hasPort ? currentUri.port : 443,
          )
        : Future.value((
            valid: hopCertificateValid,
            warning: hopCertificateWarning,
          ));

    var webRiskThreats = const <String>[];
    DateTime? domainRegisteredAt;
    var onlineCheckUsed = false;
    var urlhausChecked = false;
    String? urlhausThreat;

    if (checkOnline && !blockedPrivateTarget) {
      final lookupUrl = currentUri.removeFragment().toString();
      final webRiskFuture = _checkWebRisk(lookupUrl);
      final rdapFuture = _checkRdapRegistrationDate(currentUri.host);
      final urlhausFuture = _checkUrlhaus(lookupUrl);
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
      originalUrl: extracted,
      finalUri: currentUri,
      redirectChain: redirectChain,
      networkError: networkError,
      extraWarning: nonWebWarning,
      webRiskThreats: webRiskThreats,
      onlineCheckUsed: onlineCheckUsed,
      onlineCheckRequested: checkOnline,
      domainRegisteredAt: domainRegisteredAt,
      certificateValid: tlsResult.valid,
      certificateWarning: tlsResult.warning,
      urlhausChecked: urlhausChecked,
      urlhausThreat: urlhausThreat,
      downgradedFromHttps: downgradedFromHttps,
      blockedPrivateTarget: blockedPrivateTarget,
    );

    if (checkOnline && isGeminiConfigured && baseResult.warnings.isNotEmpty) {
      final aiExplanation = await _generatePlainEnglishExplanation(baseResult);
      if (aiExplanation != null && aiExplanation.isNotEmpty) {
        return baseResult.copyWith(aiExplanation: aiExplanation);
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
      _debugLog(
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
      _debugLog('[WebRisk] url=$targetUrl error=timeout');
      return (
        threats: const <String>[],
        error: 'Google Web Risk took too long to respond.',
      );
    } catch (e) {
      _debugLog('[WebRisk] url=$targetUrl error=$e');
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
      _debugLog(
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
      _debugLog('[RDAP] domain=$registrableDomain error=timeout');
      return null;
    } catch (e) {
      _debugLog('[RDAP] domain=$registrableDomain error=$e');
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
      _debugLog(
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
      _debugLog('[URLhaus] url=$targetUrl error=timeout');
      return (checked: false, threat: null);
    } catch (e) {
      _debugLog('[URLhaus] url=$targetUrl error=$e');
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
    'paypal': (
      label: 'PayPal',
      domains: {'paypal.com', 'paypal.me', 'paypal.com.au'},
    ),
    'apple': (
      label: 'Apple',
      domains: {'apple.com', 'icloud.com', 'apple.co', 'apple.com.au'},
    ),
    'microsoft': (
      label: 'Microsoft',
      domains: {
        'microsoft.com',
        'live.com',
        'office.com',
        'outlook.com',
        'microsoft.com.au',
      },
    ),
    'amazon': (
      label: 'Amazon',
      domains: {
        'amazon.com',
        'amazon.com.au',
        'amazon.co.uk',
        'amazon.ca',
        'amazon.de',
        'amazon.co.jp',
        'amzn.to',
      },
    ),
    'google': (
      label: 'Google',
      domains: {
        'google.com',
        'google.com.au',
        'google.co.uk',
        'google.ca',
        'youtube.com',
        'youtu.be',
        'gmail.com',
      },
    ),
    'netflix': (
      label: 'Netflix',
      domains: {'netflix.com', 'netflix.com.au'},
    ),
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
    'dhl': (label: 'DHL', domains: {'dhl.com', 'dhl.com.au', 'dhl.co.uk'}),
    'fedex': (label: 'FedEx', domains: {'fedex.com', 'fedex.com.au'}),
    'nab': (label: 'NAB', domains: {'nab.com.au'}),
    'anz': (label: 'ANZ', domains: {'anz.com.au', 'anz.com'}),
    'ato': (label: 'ATO', domains: {'ato.gov.au'}),
  };

  static const _phishingContextKeywords = {
    'login',
    'signin',
    'verify',
    'secure',
    'security',
    'account',
    'update',
    'support',
    'billing',
    'confirm',
    'auth',
    'portal',
    'online',
    'track',
    'parcel',
    'delivery',
    'refund',
    'claim',
    'service',
    'help',
    'pay',
    'web',
    'mail',
    'id',
    'hub',
    'center',
    'centre',
    'alert',
    'notice',
    'info',
    'app',
    'check',
    'desk',
    'sms',
    'express',
    'redelivery',
    'reschedule',
    'package',
    'hold',
    'fee',
    'tax',
  };

  static final _digitRegex = RegExp(r'\d');
  static final _nonAsciiRegex = RegExp(r'[^\x00-\x7F]');

  String _stripIpv6Brackets(String host) {
    final trimmed = host.trim().toLowerCase();
    if (trimmed.startsWith('[') && trimmed.endsWith(']') && trimmed.length > 2) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }

  bool _isPrivateOrLocalHostName(String host) {
    var normalized = _stripIpv6Brackets(host);
    while (normalized.endsWith('.')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (normalized.isEmpty) return true;
    if (normalized == 'localhost' ||
        normalized.endsWith('.localhost') ||
        normalized.endsWith('.local') ||
        normalized.endsWith('.internal')) {
      return true;
    }
    final parsedIp = InternetAddress.tryParse(normalized);
    if (parsedIp != null) {
      return _isDisallowedAddress(parsedIp);
    }
    return false;
  }

  bool _isDisallowedAddress(InternetAddress addr) {
    if (addr.isLoopback || addr.isLinkLocal || addr.isMulticast) {
      return true;
    }
    final bytes = addr.rawAddress;
    if (addr.type == InternetAddressType.IPv4 && bytes.length == 4) {
      return _isDisallowedIpv4Bytes(bytes);
    }
    if (addr.type == InternetAddressType.IPv6 && bytes.length == 16) {
      final allZero = bytes.every((b) => b == 0);
      if (allZero) return true;
      final isLoopback = bytes.sublist(0, 15).every((b) => b == 0) &&
          bytes[15] == 1;
      if (isLoopback) return true;
      // Unique local fc00::/7
      if ((bytes[0] & 0xfe) == 0xfc) return true;
      // Link-local fe80::/10
      if (bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80) return true;
      // IPv4-mapped ::ffff:0:0/96
      final isV4Mapped = bytes.sublist(0, 10).every((b) => b == 0) &&
          bytes[10] == 0xff &&
          bytes[11] == 0xff;
      if (isV4Mapped) {
        return _isDisallowedIpv4Bytes(bytes.sublist(12, 16));
      }
    }
    return false;
  }

  bool _isDisallowedIpv4Bytes(List<int> bytes) {
    final b0 = bytes[0];
    final b1 = bytes[1];
    if (b0 == 0) return true; // 0.0.0.0/8
    if (b0 == 10) return true; // 10.0.0.0/8
    if (b0 == 100 && b1 >= 64 && b1 <= 127) return true; // 100.64.0.0/10
    if (b0 == 127) return true; // 127.0.0.0/8
    if (b0 == 169 && b1 == 254) return true; // 169.254.0.0/16
    if (b0 == 172 && b1 >= 16 && b1 <= 31) return true; // 172.16.0.0/12
    if (b0 == 192 && b1 == 168) return true; // 192.168.0.0/16
    if (b0 >= 224) return true; // Multicast & reserved
    return false;
  }

  Future<bool> _isPrivateOrLocalTarget(String host) async {
    if (_isPrivateOrLocalHostName(host)) return true;
    final clean = _stripIpv6Brackets(host);
    if (InternetAddress.tryParse(clean) != null) {
      return false;
    }
    try {
      final addresses = await InternetAddress.lookup(clean)
          .timeout(const Duration(seconds: 1));
      return addresses.any(_isDisallowedAddress);
    } catch (_) {
      return false;
    }
  }

  bool _isPhishingCompound(String token, String normToken, String brand) {
    final source = token.contains(brand)
        ? token
        : normToken.contains(brand)
            ? normToken
            : null;
    if (source == null) return false;
    final remainder = source.replaceAll(brand, '');
    if (remainder.isEmpty) return true;
    if (_digitRegex.hasMatch(remainder)) return true;
    return _phishingContextKeywords.any(remainder.contains);
  }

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
    final normalizedPrimary = _normalizeLookalikes(primaryLabel);

    for (final entry in _protectedBrands.entries) {
      final brand = entry.key;
      final info = entry.value;
      if (info.domains.contains(registrable)) continue;

      final matchedToken = tokens.any((t) {
        final normT = _normalizeLookalikes(t);
        if (t == brand || normT == brand) return true;
        if (brand.length >= 5) {
          return _isPhishingCompound(t, normT, brand);
        }
        return false;
      });

      final matchedTypo = brand.length >= 5 &&
          (_levenshtein(primaryLabel, brand) <= 1 ||
              _levenshtein(normalizedPrimary, brand) <= 1);

      if (matchedToken || matchedTypo) {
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
    bool onlineCheckRequested = false,
    DateTime? domainRegisteredAt,
    bool? certificateValid,
    String? certificateWarning,
    bool urlhausChecked = false,
    String? urlhausThreat,
    bool downgradedFromHttps = false,
    bool blockedPrivateTarget = false,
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
    final isPrivateTarget =
        blockedPrivateTarget || _isPrivateOrLocalHostName(host);

    if (isPrivateTarget) {
      warnings.add(
        'Points to a private or local network address ($host), which is unsafe to open.',
      );
    }

    if (downgradedFromHttps) {
      warnings.add(
        'Downgraded from encrypted HTTPS to unencrypted HTTP during a redirect.',
      );
    }

    final brandWarning = _detectBrandImpersonation(host);
    if (brandWarning != null) {
      warnings.add(brandWarning);
    }

    final queryResult = _inspectQueryParams(finalUri);
    if (queryResult.openRedirectWarning != null) {
      warnings.add(queryResult.openRedirectWarning!);
    }

    if (finalUri.scheme != 'https' && !downgradedFromHttps) {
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

    final hasHomographHost = host.contains('xn--') ||
        _nonAsciiRegex.hasMatch(host) ||
        host.contains('%');
    if (host.contains('xn--')) {
      warnings.add(
        'Uses Punycode (xn--), which can disguise lookalike characters.',
      );
    } else if (_nonAsciiRegex.hasMatch(host) || host.contains('%')) {
      warnings.add(
        'Uses non-ASCII or encoded characters in the web address, which can disguise lookalike domains.',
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
        isPrivateTarget ||
        downgradedFromHttps ||
        isVeryNewDomain ||
        finalUri.userInfo.isNotEmpty ||
        _ipv4Regex.hasMatch(host) ||
        hasHomographHost) {
      riskLevel = RiskLevel.high;
    } else if (warnings.isNotEmpty) {
      riskLevel = RiskLevel.caution;
    } else {
      riskLevel = RiskLevel.safe;
    }

    final structureIssuesFound = extraWarning != null ||
        brandWarning != null ||
        isPrivateTarget ||
        downgradedFromHttps ||
        queryResult.openRedirectWarning != null ||
        finalUri.userInfo.isNotEmpty ||
        _ipv4Regex.hasMatch(host) ||
        host.contains(':') ||
        hasHomographHost ||
        labels.length > 4 ||
        (labels.isNotEmpty && _highRiskTlds.contains(labels.last)) ||
        redirectChain.length > 1;

    return DomainValidationResult(
      originalUrl: originalUrl,
      finalUrl: finalUri.toString(),
      domain: host,
      riskLevel: riskLevel,
      warnings: warnings,
      redirectChain: redirectChain,
      networkError: networkError,
      onlineCheckUsed: onlineCheckUsed,
      onlineCheckRequested: onlineCheckRequested,
      domainRegisteredAt: domainRegisteredAt,
      certificateValid: certificateValid,
      urlhausChecked: urlhausChecked,
      cleanedUrl: queryResult.cleanedUrl,
      registrableDomain: _extractRegistrableDomain(host),
      structureIssuesFound: structureIssuesFound,
      webRiskFlagged: webRiskThreats.isNotEmpty,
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

      _debugLog('[Gemini] primary status=${response.statusCode}');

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
        _debugLog('[Gemini] express fallback status=${response.statusCode}');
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
      _debugLog('[Gemini] error=timeout');
      return null;
    } catch (e) {
      _debugLog('[Gemini] error=$e');
      return null;
    }
  }

  Uri? _parseUri(String input) => _parseStaticUri(input);
}
