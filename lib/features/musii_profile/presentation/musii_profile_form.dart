import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../data/musii_account_controller.dart';
import '../domain/musii_profile.dart';

Future<void> showMusiiProfileForm(
  BuildContext context,
  MusiiAccountController account,
  ProfileOperation operation, {
  Future<bool> Function()? leaveJam,
  String? jamNotice,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  CupertinoPageRoute(
    builder: (_) => _ProfileForm(
      account: account,
      operation: operation,
      leaveJam: leaveJam,
      jamNotice: jamNotice,
    ),
  ),
);

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({
    required this.account,
    required this.operation,
    this.leaveJam,
    this.jamNotice,
  });

  final MusiiAccountController account;
  final ProfileOperation operation;
  final Future<bool> Function()? leaveJam;
  final String? jamNotice;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _current = TextEditingController();
  late final String? _owner;
  int? _revision;
  late final bool _hasPassword = widget.account.profile?.hasPassword ?? false;
  Timer? _availabilityDebounce;
  String? _availability;
  String? _error;
  bool _saving = false;
  bool _obscured = true;
  bool _deletionConfirmed = false;

  ProfileOperation get _operation => widget.operation;

  String get _title => switch (_operation) {
    ProfileOperation.displayName => 'Display Name',
    ProfileOperation.username => 'Username',
    ProfileOperation.password =>
      _hasPassword ? 'Change Password' : 'Set Password',
    ProfileOperation.delete => 'Delete Account',
    _ => 'Sign In',
  };

  @override
  void initState() {
    super.initState();
    _owner = widget.account.profile?.userId;
    _revision = widget.account.profile?.profileRevision;
    if (_operation == ProfileOperation.username) {
      _name.text = widget.account.profile?.username ?? '';
    }
    if (_operation == ProfileOperation.displayName) {
      _name.text = widget.account.profile?.displayName ?? '';
    }
  }

  @override
  void dispose() {
    _availabilityDebounce?.cancel();
    _name.dispose();
    _password.dispose();
    _confirm.dispose();
    _current.dispose();
    super.dispose();
  }

  void _nameChanged(String value) {
    setState(() {
      _error = null;
      _availability = null;
    });
    _availabilityDebounce?.cancel();
    if (_operation != ProfileOperation.username ||
        validateMusiiUsername(value) != null ||
        normalizeMusiiUsername(value) == widget.account.profile?.username) {
      return;
    }
    _availabilityDebounce = Timer(const Duration(milliseconds: 450), () async {
      final result = await widget.account.checkUsername(value);
      if (!mounted || _name.text != value || _saving) return;
      setState(
        () => _availability = switch (result.dataOrNull?['available']) {
          true => 'Username available',
          false => 'Username already taken',
          _ => 'Could not check availability. You can still try to save.',
        },
      );
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final data = <String, dynamic>{
      if (_revision != null) 'profileRevision': _revision,
    };
    String? error;
    switch (_operation) {
      case ProfileOperation.displayName:
        error = validateProfileName(_name.text);
        data['displayName'] = _name.text.trim();
      case ProfileOperation.username:
      case ProfileOperation.signIn:
      case ProfileOperation.delete:
        error = validateMusiiUsername(_name.text);
        data['username'] = normalizeMusiiUsername(_name.text);
        if (_operation == ProfileOperation.signIn) {
          error ??= validateMusiiPassword(_password.text);
          data['password'] = _password.text;
        }
        if (_operation == ProfileOperation.delete) {
          if (data['username'] != widget.account.profile?.username &&
              !_deletionConfirmed) {
            error ??= 'Enter your current username to confirm deletion.';
          }
          if (_hasPassword) {
            error ??= validateMusiiPassword(_current.text);
            data['currentPassword'] = _current.text;
          }
        }
      case ProfileOperation.password:
        error = validateMusiiPassword(_password.text, newPassword: true);
        if (_password.text != _confirm.text) {
          error ??= 'The passwords do not match.';
        }
        data['password'] = _password.text;
        if (_hasPassword) {
          error ??= validateMusiiPassword(_current.text);
          data['currentPassword'] = _current.text;
        }
      default:
        return;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_operation == ProfileOperation.delete && !_deletionConfirmed) {
        final leave = widget.leaveJam;
        if (leave != null && !await leave()) {
          if (mounted) {
            setState(
              () => _error = 'Could not leave the Jam. Check your connection and try again.',
            );
          }
          return;
        }
        _deletionConfirmed = true;
      }
      if (_operation == ProfileOperation.signIn && widget.leaveJam != null) {
        if (!await widget.leaveJam!()) {
          if (mounted) {
            setState(() => _error = 'Could not leave the Jam. Try again.');
          }
          return;
        }
      }
      final failure = await widget.account.submit(
        _operation,
        data: data,
        expectedUserId: _owner,
      );
      if (!mounted) return;
      if (failure == null) {
        if (_operation == ProfileOperation.signIn ||
            _operation == ProfileOperation.password) {
          TextInput.finishAutofillContext();
        }
        Navigator.pop(context);
      } else {
        if (failure.technicalDetails == 'PROFILE_CHANGED') {
          await widget.account.refresh(force: true);
          _revision = widget.account.profile?.profileRevision;
        }
        if (mounted) setState(() => _error = failure.message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _secret(
    TextEditingController controller,
    String placeholder, {
    required String hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: CupertinoTextField(
      controller: controller,
      placeholder: placeholder,
      obscureText: _obscured,
      enableSuggestions: false,
      autocorrect: false,
      autofillHints: [hint],
      enabled: !_saving,
      padding: const EdgeInsets.all(AppSpacing.md),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final destructive = _operation == ProfileOperation.delete;
    final editingPassword = _operation == ProfileOperation.password;
    final signingIn = _operation == ProfileOperation.signIn;
    return PopScope(
      canPop: !_saving,
      child: CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          middle: Text(_title),
        ),
        child: SafeArea(
          child: AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (destructive) ...[
                  const Text(
                    'This permanently deletes your Musii account and profile. Enter your username to confirm.',
                  ),
                  if (widget.jamNotice case final notice?) Text(notice),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (signingIn && widget.jamNotice != null) ...[
                  Text(widget.jamNotice!),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!editingPassword)
                  CupertinoTextField(
                    controller: _name,
                    placeholder: _operation == ProfileOperation.displayName
                        ? 'Display name'
                        : 'Username',
                    autocorrect: false,
                    enabled: !_saving,
                    textCapitalization:
                        _operation == ProfileOperation.displayName
                        ? TextCapitalization.words
                        : TextCapitalization.none,
                    autofillHints: signingIn
                        ? const [AutofillHints.username]
                        : null,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    onChanged: _nameChanged,
                  ),
                if (_availability case final feedback?)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: Text(feedback),
                    ),
                  ),
                if (editingPassword ||
                    signingIn ||
                    (destructive && _hasPassword)) ...[
                  const SizedBox(height: AppSpacing.sm),
                  if (_hasPassword && !signingIn)
                    _secret(
                      _current,
                      'Current password',
                      hint: AutofillHints.password,
                    ),
                  if (signingIn)
                    _secret(
                      _password,
                      'Password',
                      hint: AutofillHints.password,
                    ),
                  if (editingPassword) ...[
                    _secret(
                      _password,
                      'New password',
                      hint: AutofillHints.newPassword,
                    ),
                    _secret(
                      _confirm,
                      'Confirm new password',
                      hint: AutofillHints.newPassword,
                    ),
                    const Text(passwordHelp),
                    if (_hasPassword)
                      const Text(
                        'Changing your password signs out your other devices.',
                      ),
                  ],
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: _saving
                          ? null
                          : () => setState(() => _obscured = !_obscured),
                      child: Text(
                        _obscured ? 'Show password' : 'Hide password',
                      ),
                    ),
                  ),
                ],
                if (_error case final error?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: TextStyle(
                        color: CupertinoColors.destructiveRed.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                CupertinoButton.filled(
                  color: destructive
                      ? CupertinoColors.destructiveRed.resolveFrom(context)
                      : null,
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const CupertinoActivityIndicator()
                      : Text(destructive || signingIn ? _title : 'Save'),
                ),
                if (signingIn) ...[
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'If you forgot your password, there is no reset option. A passwordless account can only set a password from a device that is still signed in.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
