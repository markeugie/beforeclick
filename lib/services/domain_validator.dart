import 'dart:async';
import 'package:http/http.dart' as http;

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
  });

  final String originalUrl;
  final String finalUrl;
  final String domain;
  final RiskLevel riskLevel;
  final List<String> warnings;
  final List<String> redirectChain;
  final String? networkError;

  bool get isSafe => riskLevel == RiskLevel.safe;
}

class DomainValidator {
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

  Future<DomainValidationResult> validate(String rawInput) async {
    final trimmed = rawInput.trim();
    final warnings = <String>[];
    final redirectChain = <String>[];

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

    var currentUri = parsed;
    redirectChain.add(currentUri.toString());
    String? networkError;

    final client = http.Client();
    try {
      for (var i = 0; i < 5; i++) {
        final request = http.Request('HEAD', currentUri)
          ..followRedirects = false;
        var streamed = await client
            .send(request)
            .timeout(const Duration(seconds: 6));

        if (streamed.statusCode == 405 || streamed.statusCode == 501) {
          await streamed.stream.drain<void>();
          final getRequest = http.Request('GET', currentUri)
            ..followRedirects = false;
          streamed = await client
              .send(getRequest)
              .timeout(const Duration(seconds: 6));
        }

        final location = streamed.headers['location'];
        final status = streamed.statusCode;
        await streamed.stream.drain<void>();

        if (status >= 300 && status < 400 && location != null && location.isNotEmpty) {
          final nextUri = currentUri.resolve(location);
          if (nextUri.scheme != 'http' && nextUri.scheme != 'https') {
            warnings.add('Redirects to non-web scheme: ${nextUri.scheme}');
            break;
          }
          currentUri = nextUri;
          redirectChain.add(currentUri.toString());
        } else {
          break;
        }
      }
    } on TimeoutException {
      networkError = 'Timed out while checking redirects.';
    } catch (e) {
      networkError = 'Could not reach host ($e).';
    } finally {
      client.close();
    }

    final finalUri = currentUri;
    final host = finalUri.host.toLowerCase();

    if (finalUri.scheme != 'https') {
      warnings.add('Connection is not encrypted (uses HTTP instead of HTTPS).');
    }

    if (finalUri.userInfo.isNotEmpty) {
      warnings.add('URL contains embedded credentials (@), a common phishing trick.');
    }

    if (_ipv4Regex.hasMatch(host) || host.contains(':')) {
      warnings.add('Uses a raw IP address instead of a domain name.');
    }

    if (host.contains('xn--')) {
      warnings.add('Uses Punycode (xn--), which can disguise lookalike characters.');
    }

    final labels = host.split('.').where((part) => part.isNotEmpty).toList();
    if (labels.length > 4) {
      warnings.add('Unusually deep subdomain structure (${labels.length} levels).');
    }

    if (labels.isNotEmpty && _highRiskTlds.contains(labels.last)) {
      warnings.add('Uses a frequently abused top-level domain (.${labels.last}).');
    }

    if (redirectChain.length > 1) {
      warnings.add('Redirected ${redirectChain.length - 1} time(s) to $host.');
    }

    final RiskLevel riskLevel;
    if (finalUri.userInfo.isNotEmpty ||
        _ipv4Regex.hasMatch(host) ||
        host.contains('xn--')) {
      riskLevel = RiskLevel.high;
    } else if (warnings.isNotEmpty) {
      riskLevel = RiskLevel.caution;
    } else {
      riskLevel = RiskLevel.safe;
    }

    return DomainValidationResult(
      originalUrl: trimmed,
      finalUrl: finalUri.toString(),
      domain: host,
      riskLevel: riskLevel,
      warnings: warnings,
      redirectChain: redirectChain,
      networkError: networkError,
    );
  }

  Uri? _parseUri(String input) {
    final withScheme = input.contains('://') ? input : 'https://$input';
    final uri = Uri.tryParse(withScheme);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri;
  }
}
