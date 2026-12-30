import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const String defaultFamilyApiBaseUrl = String.fromEnvironment(
  'FAMILY_API_BASE_URL',
  defaultValue: 'https://linksniff-monitor.markeugienoleal.workers.dev',
);

const String _validCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

enum FamilyRole { none, owner, member }

/// Strips dashes/spaces/underscores and uppercases a short family code.
String normalizeFamilyCode(String raw) {
  return raw
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'[\s\-_]'), '');
}

/// Validates a normalized 6-character unambiguous family code.
bool isValidFamilyCode(String raw) {
  final cleaned = normalizeFamilyCode(raw);
  if (cleaned.length != 6) return false;
  for (final codeUnit in cleaned.codeUnits) {
    final ch = String.fromCharCode(codeUnit);
    if (!_validCodeAlphabet.contains(ch)) return false;
  }
  return true;
}

/// Formats a 6-character code like `K7P4M9` as `K7P-4M9` for easy reading.
String formatFamilyCode(String raw) {
  final cleaned = normalizeFamilyCode(raw);
  if (cleaned.length <= 3) return cleaned;
  if (cleaned.length >= 6) {
    return '${cleaned.substring(0, 3)}-${cleaned.substring(3, 6)}';
  }
  return '${cleaned.substring(0, 3)}-${cleaned.substring(3)}';
}

class FamilyInvite {
  const FamilyInvite({
    required this.code,
    required this.formattedCode,
    required this.expiresAt,
  });

  final String code;
  final String formattedCode;
  final DateTime? expiresAt;

  Map<String, dynamic> toJson() => {
        'code': code,
        'formattedCode': formattedCode,
        'expiresAt': expiresAt?.toIso8601String(),
      };

  static FamilyInvite? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final code = raw['code']?.toString() ?? '';
    if (code.isEmpty) return null;
    final formatted = raw['formattedCode']?.toString();
    final expiresRaw = raw['expiresAt']?.toString();
    return FamilyInvite(
      code: code,
      formattedCode: (formatted != null && formatted.isNotEmpty)
          ? formatted
          : formatFamilyCode(code),
      expiresAt: expiresRaw != null ? DateTime.tryParse(expiresRaw) : null,
    );
  }
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.label,
    required this.platform,
    required this.joinedAt,
  });

  final String id;
  final String label;
  final String platform;
  final DateTime? joinedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'platform': platform,
        'joinedAt': joinedAt?.toIso8601String(),
      };

  static FamilyMember? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    final joinedRaw = raw['joinedAt']?.toString();
    return FamilyMember(
      id: id,
      label: raw['label']?.toString() ?? 'Family phone',
      platform: raw['platform']?.toString() ?? 'android',
      joinedAt: joinedRaw != null ? DateTime.tryParse(joinedRaw) : null,
    );
  }
}

class FamilyState {
  const FamilyState({
    this.role = FamilyRole.none,
    this.active = false,
    this.groupId,
    this.planId = 'com.app.linksniff.pro.family',
    this.maxMembers = 5,
    this.memberCount = 0,
    this.invite,
    this.members = const [],
    this.ownerToken,
    this.memberToken,
    this.memberId,
    this.memberLabel,
  });

  static const empty = FamilyState();

  final FamilyRole role;
  final bool active;
  final String? groupId;
  final String planId;
  final int maxMembers;
  final int memberCount;
  final FamilyInvite? invite;
  final List<FamilyMember> members;
  final String? ownerToken;
  final String? memberToken;
  final String? memberId;
  final String? memberLabel;

  bool get isActiveFamily => active && role != FamilyRole.none;
  bool get isOwner => active && role == FamilyRole.owner;
  bool get isMember => active && role == FamilyRole.member;

  FamilyState copyWith({
    FamilyRole? role,
    bool? active,
    String? groupId,
    String? planId,
    int? maxMembers,
    int? memberCount,
    FamilyInvite? invite,
    bool clearInvite = false,
    List<FamilyMember>? members,
    String? ownerToken,
    String? memberToken,
    String? memberId,
    String? memberLabel,
  }) {
    return FamilyState(
      role: role ?? this.role,
      active: active ?? this.active,
      groupId: groupId ?? this.groupId,
      planId: planId ?? this.planId,
      maxMembers: maxMembers ?? this.maxMembers,
      memberCount: memberCount ?? this.memberCount,
      invite: clearInvite ? null : (invite ?? this.invite),
      members: members ?? this.members,
      ownerToken: ownerToken ?? this.ownerToken,
      memberToken: memberToken ?? this.memberToken,
      memberId: memberId ?? this.memberId,
      memberLabel: memberLabel ?? this.memberLabel,
    );
  }

  Map<String, dynamic> toJson() => {
        'role': role.name,
        'active': active,
        'groupId': groupId,
        'planId': planId,
        'maxMembers': maxMembers,
        'memberCount': memberCount,
        'invite': invite?.toJson(),
        'members': members.map((m) => m.toJson()).toList(),
        'ownerToken': ownerToken,
        'memberToken': memberToken,
        'memberId': memberId,
        'memberLabel': memberLabel,
      };

  static FamilyState fromJson(Map<String, dynamic> json) {
    final roleRaw = json['role']?.toString() ?? 'none';
    final role = switch (roleRaw) {
      'owner' => FamilyRole.owner,
      'member' => FamilyRole.member,
      _ => FamilyRole.none,
    };
    final rawMembers = json['members'];
    final members = <FamilyMember>[];
    if (rawMembers is List) {
      for (final item in rawMembers) {
        final parsed = FamilyMember.fromJson(item);
        if (parsed != null) members.add(parsed);
      }
    }
    return FamilyState(
      role: role,
      active: json['active'] == true,
      groupId: json['groupId']?.toString(),
      planId: json['planId']?.toString() ?? 'com.app.linksniff.pro.family',
      maxMembers: (json['maxMembers'] as num?)?.toInt() ?? 5,
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      invite: FamilyInvite.fromJson(json['invite']),
      members: members,
      ownerToken: json['ownerToken']?.toString(),
      memberToken: json['memberToken']?.toString(),
      memberId: json['memberId']?.toString(),
      memberLabel: json['memberLabel']?.toString(),
    );
  }
}

class FamilySharingException implements Exception {
  const FamilySharingException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

abstract class FamilySharingService {
  Future<FamilyState> loadLocalState();
  Future<FamilyState> refreshStatus(FamilyState current);
  Future<FamilyState> createOrGetInvite({
    required FamilyState current,
    bool regenerate = false,
  });
  Future<FamilyState> revokeInvite(FamilyState current);
  Future<FamilyState> removeMember({
    required FamilyState current,
    required String memberId,
  });
  Future<FamilyState> joinWithCode({
    required String code,
    String? memberLabel,
  });
  Future<FamilyState> leaveFamily(FamilyState current);
}

class HttpFamilySharingService implements FamilySharingService {
  HttpFamilySharingService({
    String? baseUrl,
    http.Client? client,
    MethodChannel? channel,
  })  : _baseUrl = (baseUrl ?? defaultFamilyApiBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _channel = channel ?? const MethodChannel('linksniff/share');

  final String _baseUrl;
  final http.Client _client;
  final MethodChannel _channel;
  String? _cachedDeviceId;
  FamilyState? _cachedState;

  String get _platformName =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  Future<String> _getDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.length >= 8) {
      return _cachedDeviceId!;
    }
    try {
      final raw = await _channel.invokeMethod<String>('getDeviceId');
      if (raw != null && raw.trim().length >= 8) {
        _cachedDeviceId = raw.trim();
        return _cachedDeviceId!;
      }
    } catch (_) {}
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    _cachedDeviceId =
        'ls-${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
    return _cachedDeviceId!;
  }

  Future<void> _saveLocalState(FamilyState state) async {
    _cachedState = state;
    try {
      if (state.role == FamilyRole.none && !state.active) {
        await _channel.invokeMethod<void>('saveFamilyState', null);
      } else {
        await _channel.invokeMethod<void>(
          'saveFamilyState',
          jsonEncode(state.toJson()),
        );
      }
    } catch (_) {}
  }

  @override
  Future<FamilyState> loadLocalState() async {
    if (_cachedState != null) return _cachedState!;
    try {
      final raw = await _channel.invokeMethod<String>('getFamilyState');
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _cachedState = FamilyState.fromJson(decoded);
          return _cachedState!;
        }
      }
    } catch (_) {}
    _cachedState = FamilyState.empty;
    return FamilyState.empty;
  }

  Map<String, String> _baseHeaders({
    String? ownerToken,
    String? memberToken,
  }) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'User-Agent': 'LinkSniff-App/1.0',
    };
    if (ownerToken != null && ownerToken.isNotEmpty) {
      headers['X-LinkSniff-Owner-Token'] = ownerToken;
    }
    if (memberToken != null && memberToken.isNotEmpty) {
      headers['X-LinkSniff-Member-Token'] = memberToken;
    }
    return headers;
  }

  Map<String, dynamic> _decodeJson(http.Response response) {
    try {
      final parsed = jsonDecode(response.body);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {}
    return const {};
  }

  Never _throwHttpError(http.Response response, String fallback) {
    final json = _decodeJson(response);
    final msg = json['error']?.toString();
    throw FamilySharingException(
      (msg != null && msg.isNotEmpty) ? msg : fallback,
      statusCode: response.statusCode,
    );
  }

  Future<http.Response> _runRequest(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(const Duration(seconds: 12));
    } catch (_) {
      throw const FamilySharingException(
        'Couldn’t reach LinkSniff right now. Check your internet and try again.',
      );
    }
  }

  @override
  Future<FamilyState> refreshStatus(FamilyState current) async {
    if ((current.ownerToken ?? '').isEmpty &&
        (current.memberToken ?? '').isEmpty) {
      return current;
    }
    final deviceId = await _getDeviceId();
    final uri = Uri.parse(
      '$_baseUrl/family/status?deviceId=${Uri.encodeQueryComponent(deviceId)}',
    );
    final response = await _runRequest(
      () => _client.get(
        uri,
        headers: _baseHeaders(
          ownerToken: current.ownerToken,
          memberToken: current.memberToken,
        ),
      ),
    );
    if (response.statusCode != 200) {
      _throwHttpError(response, 'Could not refresh family sharing status.');
    }
    final json = _decodeJson(response);
    final active = json['active'] == true;
    final roleRaw = json['role']?.toString() ?? 'none';
    if (!active || roleRaw == 'none') {
      await _saveLocalState(FamilyState.empty);
      return FamilyState.empty;
    }

    final parsed = FamilyState.fromJson({
      ...json,
      'ownerToken': roleRaw == 'owner' ? current.ownerToken : null,
      'memberToken': roleRaw == 'member' ? current.memberToken : null,
    });
    await _saveLocalState(parsed);
    return parsed;
  }

  @override
  Future<FamilyState> createOrGetInvite({
    required FamilyState current,
    bool regenerate = false,
  }) async {
    final deviceId = await _getDeviceId();
    final uri = Uri.parse('$_baseUrl/family/invite');
    final response = await _runRequest(
      () => _client.post(
        uri,
        headers: _baseHeaders(ownerToken: current.ownerToken),
        body: jsonEncode({
          'deviceId': deviceId,
          if ((current.ownerToken ?? '').isNotEmpty)
            'ownerToken': current.ownerToken,
          'regenerate': regenerate,
        }),
      ),
    );
    if (response.statusCode != 200) {
      _throwHttpError(response, 'Could not create a family invite code right now.');
    }
    final json = _decodeJson(response);
    final nextToken = json['ownerToken']?.toString();
    final parsed = FamilyState.fromJson({
      ...json,
      'invite': {
        'code': json['code'],
        'formattedCode': json['formattedCode'],
        'expiresAt': json['expiresAt'],
      },
      'ownerToken': (nextToken != null && nextToken.isNotEmpty)
          ? nextToken
          : current.ownerToken,
    });
    await _saveLocalState(parsed);
    return parsed;
  }

  @override
  Future<FamilyState> revokeInvite(FamilyState current) async {
    final deviceId = await _getDeviceId();
    final uri = Uri.parse('$_baseUrl/family/revoke-invite');
    final response = await _runRequest(
      () => _client.post(
        uri,
        headers: _baseHeaders(ownerToken: current.ownerToken),
        body: jsonEncode({
          'deviceId': deviceId,
          'ownerToken': current.ownerToken ?? '',
        }),
      ),
    );
    if (response.statusCode != 200) {
      _throwHttpError(response, 'Could not cancel the invite code.');
    }
    final next = current.copyWith(clearInvite: true);
    await _saveLocalState(next);
    return next;
  }

  @override
  Future<FamilyState> removeMember({
    required FamilyState current,
    required String memberId,
  }) async {
    final deviceId = await _getDeviceId();
    final uri = Uri.parse('$_baseUrl/family/remove-member');
    final response = await _runRequest(
      () => _client.post(
        uri,
        headers: _baseHeaders(ownerToken: current.ownerToken),
        body: jsonEncode({
          'deviceId': deviceId,
          'ownerToken': current.ownerToken ?? '',
          'memberId': memberId,
        }),
      ),
    );
    if (response.statusCode != 200) {
      _throwHttpError(response, 'Could not remove that family member.');
    }
    final json = _decodeJson(response);
    final rawMembers = json['members'];
    final members = <FamilyMember>[];
    if (rawMembers is List) {
      for (final item in rawMembers) {
        final parsed = FamilyMember.fromJson(item);
        if (parsed != null) members.add(parsed);
      }
    }
    final next = current.copyWith(
      members: members,
      memberCount: (json['memberCount'] as num?)?.toInt() ?? (1 + members.length),
      maxMembers: (json['maxMembers'] as num?)?.toInt() ?? current.maxMembers,
    );
    await _saveLocalState(next);
    return next;
  }

  @override
  Future<FamilyState> joinWithCode({
    required String code,
    String? memberLabel,
  }) async {
    final cleaned = normalizeFamilyCode(code);
    if (!isValidFamilyCode(cleaned)) {
      throw const FamilySharingException(
        'Enter the 6-character family code (like K7P-4M9).',
      );
    }
    final deviceId = await _getDeviceId();
    final uri = Uri.parse('$_baseUrl/family/join');
    final response = await _runRequest(
      () => _client.post(
        uri,
        headers: _baseHeaders(),
        body: jsonEncode({
          'deviceId': deviceId,
          'code': cleaned,
          if (memberLabel != null && memberLabel.trim().isNotEmpty)
            'memberLabel': memberLabel.trim(),
          'platform': _platformName,
        }),
      ),
    );
    if (response.statusCode != 200) {
      _throwHttpError(
        response,
        'That code didn’t match or has expired. Ask your family owner for a fresh code.',
      );
    }
    final json = _decodeJson(response);
    final parsed = FamilyState.fromJson(json);
    await _saveLocalState(parsed);
    return parsed;
  }

  @override
  Future<FamilyState> leaveFamily(FamilyState current) async {
    final deviceId = await _getDeviceId();
    final uri = Uri.parse('$_baseUrl/family/leave');
    final response = await _runRequest(
      () => _client.post(
        uri,
        headers: _baseHeaders(memberToken: current.memberToken),
        body: jsonEncode({
          'deviceId': deviceId,
          'memberToken': current.memberToken ?? '',
        }),
      ),
    );
    if (response.statusCode != 200) {
      _throwHttpError(response, 'Could not leave this family plan right now.');
    }
    await _saveLocalState(FamilyState.empty);
    return FamilyState.empty;
  }
}
