import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/family_sharing_service.dart';

Future<void> showFamilySharingSheet(
  BuildContext context, {
  required FamilySharingService service,
  required FamilyState initialState,
  required bool canHostFamily,
  required ValueChanged<FamilyState> onStateChanged,
  required Future<void> Function(String formattedCode) onShareInvite,
  VoidCallback? onUpgradeTap,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => FamilySharingSheet(
      service: service,
      initialState: initialState,
      canHostFamily: canHostFamily,
      onStateChanged: onStateChanged,
      onShareInvite: onShareInvite,
      onUpgradeTap: onUpgradeTap == null
          ? null
          : () {
              Navigator.of(sheetContext).pop();
              onUpgradeTap();
            },
    ),
  );
}

class FamilySharingSheet extends StatefulWidget {
  const FamilySharingSheet({
    super.key,
    required this.service,
    required this.initialState,
    required this.canHostFamily,
    required this.onStateChanged,
    required this.onShareInvite,
    this.onUpgradeTap,
  });

  final FamilySharingService service;
  final FamilyState initialState;
  final bool canHostFamily;
  final ValueChanged<FamilyState> onStateChanged;
  final Future<void> Function(String formattedCode) onShareInvite;
  final VoidCallback? onUpgradeTap;

  @override
  State<FamilySharingSheet> createState() => _FamilySharingSheetState();
}

class _FamilySharingSheetState extends State<FamilySharingSheet> {
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _labelController = TextEditingController();

  late FamilyState _state = widget.initialState;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    if (_state.isActiveFamily) {
      _refreshSilently();
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  void _applyState(FamilyState next) {
    _state = next;
    widget.onStateChanged(next);
  }

  Future<void> _refreshSilently() async {
    try {
      final refreshed = await widget.service.refreshStatus(_state);
      if (!mounted) return;
      setState(() {
        _applyState(refreshed);
      });
    } catch (_) {
      // Keep cached state calmly when offline.
    }
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    String? successNotice,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
      if (!mounted) return;
      if (successNotice != null) {
        setState(() => _notice = successNotice);
      }
    } on FamilySharingException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Something went wrong. Please try again in a moment.';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _createOrRegenerateInvite({bool regenerate = false}) async {
    await _runAction(
      () async {
        final next = await widget.service.createOrGetInvite(
          current: _state,
          regenerate: regenerate,
        );
        if (!mounted) return;
        setState(() => _applyState(next));
      },
      successNotice: regenerate
          ? 'Created a new invite code. Previous code no longer works.'
          : 'Your short family code is ready to share.',
    );
  }

  Future<void> _joinFamily() async {
    final code = _codeController.text.trim();
    final label = _labelController.text.trim();
    await _runAction(
      () async {
        final next = await widget.service.joinWithCode(
          code: code,
          memberLabel: label.isEmpty ? null : label,
        );
        if (!mounted) return;
        _codeController.clear();
        _labelController.clear();
        setState(() => _applyState(next));
      },
      successNotice: 'You’re in — Sniffy Family is now active on this phone.',
    );
  }

  Future<void> _copyCode(String formattedCode) async {
    await Clipboard.setData(ClipboardData(text: formattedCode));
    if (!mounted) return;
    setState(() {
      _error = null;
      _notice = 'Copied $formattedCode — send it to your family member.';
    });
  }

  Future<void> _removeMember(FamilyMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove family member?'),
        content: Text(
          '${member.label} will return to the Free plan on their next check.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _runAction(
      () async {
        final next = await widget.service.removeMember(
          current: _state,
          memberId: member.id,
        );
        if (!mounted) return;
        setState(() => _applyState(next));
      },
      successNotice: 'Removed ${member.label} from your family plan.',
    );
  }

  Future<void> _revokeInvite() async {
    await _runAction(
      () async {
        final next = await widget.service.revokeInvite(_state);
        if (!mounted) return;
        setState(() => _applyState(next));
      },
      successNotice: 'Cancelled the active invite code.',
    );
  }

  Future<void> _leaveFamily() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave family plan?'),
        content: const Text(
          'You’ll still be able to check links, and you can rejoin later with a new code.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _runAction(
      () async {
        final next = await widget.service.leaveFamily(_state);
        if (!mounted) return;
        setState(() => _applyState(next));
      },
      successNotice: 'You left the family plan.',
    );
  }

  String _formatExpiry(DateTime? dt) {
    if (dt == null) return 'Expires in 7 days';
    final local = dt.toLocal();
    final diff = local.difference(DateTime.now());
    if (diff.inDays >= 1) {
      return 'Expires in ${diff.inDays} day${diff.inDays == 1 ? '' : 's'}';
    }
    if (diff.inHours >= 1) {
      return 'Expires in ${diff.inHours} hour${diff.inHours == 1 ? '' : 's'}';
    }
    return 'Expires soon';
  }

  String _formatJoinedDate(DateTime? dt) {
    if (dt == null) return 'Joined';
    final local = dt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return 'Joined ${local.day} ${months[local.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.family_restroom_rounded,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Family Sharing',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      'Short 6-character code · No account or VPN',
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            _StatusBanner(
              text: _error!,
              isError: true,
            ),
            const SizedBox(height: 12),
          ],
          if (_notice != null) ...[
            _StatusBanner(
              text: _notice!,
              isError: false,
            ),
            const SizedBox(height: 12),
          ],
          if (_state.isMember)
            _buildMemberView(colorScheme)
          else if (_state.isOwner)
            _buildOwnerView(colorScheme)
          else
            _buildJoinOrSetupView(colorScheme),
        ],
      ),
    );
  }

  Widget _buildMemberView(ColorScheme colorScheme) {
    final spots = _state.memberCount > 0
        ? '${_state.memberCount} of ${_state.maxMembers} family spots used'
        : 'Up to ${_state.maxMembers} family members';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_rounded, color: colorScheme.primary, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'Sniffy Family active',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'This phone: ${_state.memberLabel ?? 'Family phone'}',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                spots,
                style: TextStyle(
                  fontSize: 13.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You have shared Family protection on this device — no email or password needed.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _busy ? null : _leaveFamily,
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: const Text(
            'Leave Family Plan',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildOwnerView(ColorScheme colorScheme) {
    final invite = _state.invite;
    final used = _state.memberCount > 0 ? _state.memberCount : (1 + _state.members.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Text(
                '$used of ${_state.maxMembers} family members',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              if (invite != null) ...[
                Text(
                  'Share this short code',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  invite.formattedCode,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 3,
                    fontFamily: 'monospace',
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatExpiry(invite.expiresAt),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _busy
                      ? null
                      : () => widget.onShareInvite(invite.formattedCode),
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text(
                    'Share invite code',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed:
                            _busy ? null : () => _copyCode(invite.formattedCode),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy code'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _busy
                            ? null
                            : () => _createOrRegenerateInvite(regenerate: true),
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('New code'),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: _busy ? null : _revokeInvite,
                  child: Text(
                    'Cancel active code',
                    style: TextStyle(
                      fontSize: 13,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ] else ...[
                Text(
                  'Create a 6-character code so family members can join in seconds — no long links needed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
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
                  onPressed: _busy ? null : () => _createOrRegenerateInvite(),
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.key_rounded, size: 18),
                  label: const Text(
                    'Create short invite code',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Connected Family Phones',
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        if (_state.members.isEmpty)
          Text(
            'No one else has joined yet. Send your short code to Mom, Dad, or a partner to add them.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.35,
              color: colorScheme.onSurfaceVariant,
            ),
          )
        else
          ..._state.members.map(
            (member) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    member.platform == 'ios'
                        ? Icons.phone_iphone_rounded
                        : Icons.phone_android_rounded,
                    size: 20,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member.label,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          '${member.platform == 'ios' ? 'iPhone' : 'Android'} · ${_formatJoinedDate(member.joinedAt)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove ${member.label}',
                    onPressed: _busy ? null : () => _removeMember(member),
                    icon: const Icon(Icons.person_remove_outlined, size: 20),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildJoinOrSetupView(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Have a family code?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Type the short 6-character code from your family owner (like K7P-4M9).',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                maxLength: 7,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                  fontFamily: 'monospace',
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  labelText: 'Family code',
                  hintText: 'K7P-4M9',
                  counterText: '',
                  filled: true,
                  fillColor: colorScheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _labelController,
                textCapitalization: TextCapitalization.words,
                maxLength: 32,
                decoration: InputDecoration(
                  labelText: 'Your phone’s name (optional)',
                  hintText: 'e.g. Mom’s Phone',
                  counterText: '',
                  filled: true,
                  fillColor: colorScheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _busy ? null : _joinFamily,
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Join family plan',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Share with up to 5 family members',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.canHostFamily
                    ? 'Create one short 6-character code and text it to your family. No long links or accounts needed.'
                    : 'Upgrade to Sniffy Family to invite up to 5 phones with one short code.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (widget.canHostFamily)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _busy ? null : () => _createOrRegenerateInvite(),
                  icon: const Icon(Icons.key_rounded, size: 18),
                  label: const Text(
                    'Create short invite code',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                )
              else if (widget.onUpgradeTap != null)
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: widget.onUpgradeTap,
                  child: const Text(
                    'View Sniffy Family plan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.text, required this.isError});
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isError
            ? colorScheme.errorContainer
            : colorScheme.primaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            size: 18,
            color: isError ? colorScheme.onErrorContainer : colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                color: isError
                    ? colorScheme.onErrorContainer
                    : colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
