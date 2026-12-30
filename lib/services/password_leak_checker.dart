import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class PasswordLeakCheckResult {
  const PasswordLeakCheckResult({
    required this.exposureCount,
    required this.hashPrefix,
  });

  final int exposureCount;
  final String hashPrefix;

  bool get isCompromised => exposureCount > 0;
}

class PasswordLeakCheckException implements Exception {
  const PasswordLeakCheckException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Checks passwords privately against Have I Been Pwned's Pwned Passwords API
/// using k-anonymity. Only the first 5 characters of the SHA-1 hash ever leave
/// the device; the password itself and the remaining 35 hash characters stay
/// strictly local.
class PasswordLeakChecker {
  PasswordLeakChecker({http.Client? client}) : _client = client;

  final http.Client? _client;

  static const _requestTimeout = Duration(seconds: 6);
  static const _rangeHost = 'api.pwnedpasswords.com';

  /// Pure-Dart RFC 3174 SHA-1 returning uppercase 40-character hex.
  static String sha1Hex(String input) {
    final bytes = utf8.encode(input);
    final bitLength = bytes.length * 8;

    // Pad with 0x80, then zero bytes until length % 64 == 56, then 64-bit big-endian length.
    final paddedLength = ((bytes.length + 9 + 63) ~/ 64) * 64;
    final padded = Uint8List(paddedLength);
    padded.setRange(0, bytes.length, bytes);
    padded[bytes.length] = 0x80;

    final lengthData = ByteData.sublistView(padded, paddedLength - 8);
    final highBits = (bitLength / 0x100000000).floor();
    final lowBits = bitLength & 0xFFFFFFFF;
    lengthData.setUint32(0, highBits, Endian.big);
    lengthData.setUint32(4, lowBits, Endian.big);

    var h0 = 0x67452301;
    var h1 = 0xEFCDAB89;
    var h2 = 0x98BADCFE;
    var h3 = 0x10325476;
    var h4 = 0xC3D2E1F0;

    final w = Uint32List(80);
    final data = ByteData.sublistView(padded);

    for (var offset = 0; offset < paddedLength; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = data.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 80; i++) {
        final v = w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16];
        w[i] = ((v << 1) | (v >>> 31)) & 0xFFFFFFFF;
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;

      for (var i = 0; i < 80; i++) {
        final int f;
        final int k;
        if (i < 20) {
          f = (b & c) | ((~b & 0xFFFFFFFF) & d);
          k = 0x5A827999;
        } else if (i < 40) {
          f = b ^ c ^ d;
          k = 0x6ED9EBA1;
        } else if (i < 60) {
          f = (b & c) | (b & d) | (c & d);
          k = 0x8F1BBCDC;
        } else {
          f = b ^ c ^ d;
          k = 0xCA62C1D6;
        }

        final temp = ((((a << 5) | (a >>> 27)) & 0xFFFFFFFF) + f + e + k + w[i]) &
            0xFFFFFFFF;
        e = d;
        d = c;
        c = ((b << 30) | (b >>> 2)) & 0xFFFFFFFF;
        b = a;
        a = temp;
      }

      h0 = (h0 + a) & 0xFFFFFFFF;
      h1 = (h1 + b) & 0xFFFFFFFF;
      h2 = (h2 + c) & 0xFFFFFFFF;
      h3 = (h3 + d) & 0xFFFFFFFF;
      h4 = (h4 + e) & 0xFFFFFFFF;
    }

    String hex8(int value) => value.toRadixString(16).padLeft(8, '0');
    return '${hex8(h0)}${hex8(h1)}${hex8(h2)}${hex8(h3)}${hex8(h4)}'
        .toUpperCase();
  }

  /// Checks [password] without transmitting it. Never trims [password], since
  /// leading/trailing spaces can be intentional characters.
  Future<PasswordLeakCheckResult> check(String password) async {
    if (password.isEmpty) {
      throw const PasswordLeakCheckException(
        'Enter a password first so Sniffy can check it privately.',
      );
    }

    final fullHash = sha1Hex(password);
    final prefix = fullHash.substring(0, 5);
    final suffix = fullHash.substring(5);

    final ownsClient = _client == null;
    final client = _client ?? http.Client();
    try {
      final uri = Uri.https(_rangeHost, '/range/$prefix');
      final response = await client.get(
        uri,
        headers: const {
          'Add-Padding': 'true',
          'User-Agent': 'LinkSniff-App',
        },
      ).timeout(_requestTimeout);

      if (response.statusCode != 200) {
        throw const PasswordLeakCheckException(
          'Could not reach Have I Been Pwned right now. Please try again shortly.',
        );
      }

      var matchCount = 0;
      for (final rawLine in const LineSplitter().convert(response.body)) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;
        final separator = line.indexOf(':');
        if (separator <= 0) continue;
        final candidateSuffix = line.substring(0, separator).toUpperCase();
        if (candidateSuffix == suffix) {
          final parsed = int.tryParse(line.substring(separator + 1).trim());
          if (parsed != null && parsed > 0) {
            matchCount = parsed;
          }
          break;
        }
      }

      return PasswordLeakCheckResult(
        exposureCount: matchCount,
        hashPrefix: prefix,
      );
    } on PasswordLeakCheckException {
      rethrow;
    } on TimeoutException {
      throw const PasswordLeakCheckException(
        'The check timed out. Check your internet connection and try again.',
      );
    } catch (_) {
      throw const PasswordLeakCheckException(
        'Could not check right now. Make sure you are online and try again.',
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }
}
