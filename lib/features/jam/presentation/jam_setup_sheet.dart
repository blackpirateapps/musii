part of 'jam_sheet.dart';

class _JamSheet extends StatefulWidget {
  const _JamSheet({
    required this.controller,
    required this.create,
    this.invite,
    this.activeRoomId,
  });

  final JamController controller;
  final bool create;
  final JamInvite? invite;
  final String? activeRoomId;

  @override
  State<_JamSheet> createState() => _JamSheetState();
}

class _JamSheetState extends State<_JamSheet> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  final _nameFocus = FocusNode();
  final _inviteFocus = FocusNode();
  late JamInvite? _invite = widget.invite;
  late bool _create = widget.create && widget.invite == null;
  bool _nameEdited = false;
  bool _submitting = false;
  String? _createError;
  String? _joinError;
  String? _clipboardError;

  JamController get jam => widget.controller;
  bool get _busy => _submitting || jam.busy;

  @override
  void initState() {
    super.initState();
    unawaited(jam.account?.refresh());
    if (_invite case final invite?) {
      _url.text = jam.transport.baseUrl
          .replace(
            path: '/join',
            fragment: 'room=${invite.roomId}&invite=${invite.secret}',
          )
          .toString();
    }
    unawaited(
      jam.previousName().then((name) {
        if (mounted && !_nameEdited) {
          setState(
            () => _name.text = jam.account?.profile?.displayName ?? name,
          );
        }
      }),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _nameFocus.dispose();
    _inviteFocus.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String title, String message, String action) async {
    return await showCupertinoDialog<bool>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _leave() async {
    if (jam.host &&
        !await _confirm(
          'End Jam?',
          'This ends the room for everyone.',
          'End Jam',
        )) {
      return;
    }
    if (!mounted || await jam.leave() || !mounted) return;
    if (await _confirm(
      'Leave on this device?',
      'Departure could not be confirmed. Your seat expires if you do not reconnect.',
      'Leave on this device',
    )) {
      await jam.leaveOffline();
    }
  }

  Future<void> _removeGuest(JamMember member) async {
    if (await _confirm(
          'Remove ${member.name}?',
          (jam.snapshot?.permanentInviteVersion ?? 0) > 0
              ? 'Temporary invites will expire. They can rejoin with the permanent link until you reset it.'
              : 'They will leave this Jam and existing invite links will expire.',
          'Remove guest',
        ) &&
        mounted) {
      await jam.removeGuest(member.id);
    }
  }

  void _nameChanged(String _) {
    setState(() {
      _nameEdited = true;
      _createError = _joinError = null;
    });
  }

  void _inviteChanged(String _) {
    setState(() => _joinError = _clipboardError = null);
  }

  void _selectMode(bool create) {
    if (_busy || _create == create) return;
    _nameFocus.unfocus();
    _inviteFocus.unfocus();
    setState(() => _create = create);
  }

  JamInvite? _parseInvite() {
    final raw = _url.text.trim();
    return raw.isEmpty ? null : JamInvite.parse(raw, jam.transport.baseUrl);
  }

  Future<void> _submit() async {
    if (_busy || jam.joined) return;
    final create = _create;
    final name = _setupProfile?.displayName ?? _name.text;
    final invite = create ? null : _parseInvite();
    if (normalizeJamName(name) == null || (!create && invite == null)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      if (create) {
        _createError = null;
      } else {
        _joinError = _clipboardError = null;
      }
    });
    try {
      final success = create
          ? await jam.create(name)
          : await jam.join(name, invite!);
      if (!mounted) return;
      if (!success) {
        if (create) {
          _createError = jam.message;
        } else {
          _joinError = jam.message;
        }
      } else if (!create) {
        _url.clear();
        _invite = null;
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _paste() async {
    if (_busy || _create) return;
    final draft = _url.value;
    String? pasted;
    try {
      pasted = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    } on Exception {
      // Clipboard access can be denied or unavailable.
    }
    if (!mounted || _busy || _create || _url.value != draft) return;
    if (pasted == null || pasted.isEmpty) {
      setState(
        () => _clipboardError = 'Could not paste a link. Enter it manually.',
      );
      return;
    }
    _url.value = TextEditingValue(
      text: pasted,
      selection: TextSelection.collapsed(offset: pasted.length),
    );
    _inviteChanged(pasted);
  }

  MusiiProfile? get _setupProfile =>
      jam.account?.supported == false ? null : jam.account?.profile;

  Future<void> _chooseNewProfile() async {
    if (await _confirm(
          'Start a separate Musii profile?',
          'The next Jam you join or start will create a new account with a different username.',
          'Use a new profile',
        ) &&
        mounted) {
      await jam.account?.allowNewProfile();
    }
  }

  Widget _setupProfileSummary(MusiiProfile profile) => Padding(
    padding: _setupFieldPadding,
    child: Row(
      children: [
        MusiiAvatar(
          displayName: profile.displayName,
          profile: profile,
          image: profile.hasAvatar
              ? jam.account!.repository.avatarUri(profile)
              : null,
          headers: jam.account!.avatarHeaders,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _create ? 'Starting as' : 'Joining as',
                style: const TextStyle(color: _secondary),
              ),
              Text(
                profile.displayName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _setup(BuildContext context) {
    final invite = _create ? null : _parseInvite();
    final account = jam.account;
    final profile = _setupProfile;
    final needsSignIn = account?.needsSignIn == true;
    final restoring = account?.restoring == true;
    final validation = account?.supported == true
        ? validateProfileName(_name.text)
        : normalizeJamName(_name.text) == null
        ? jamStatusMessage('INVALID_NAME')
        : null;
    final validName = profile != null || validation == null;
    final canSubmit =
        !_busy &&
        !restoring &&
        !needsSignIn &&
        validName &&
        (_create || invite != null);
    final title = _create ? 'Start a Jam' : 'Join a Jam';
    final action = account?.supported == true
        ? (_create ? 'Start Jam' : 'Join Jam')
        : (_create ? 'Create room' : 'Join room');
    final error = _create ? _createError : _joinError;

    return _JamSetupSurface(
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            _create ? 44 : 28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                alignment: AlignmentDirectional.topEnd,
                children: [
                  const Align(
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xxs),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0x99E6D9F2),
                          borderRadius: BorderRadius.all(Radius.circular(4)),
                        ),
                        child: SizedBox(width: 38, height: 5),
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size.square(44),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Semantics(
                      label: 'Close Jam setup',
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0x335E659F),
                          border: Border.fromBorderSide(
                            BorderSide(color: Color(0x2ADDE0FF)),
                          ),
                        ),
                        child: SizedBox.square(
                          dimension: 36,
                          child: Icon(
                            CupertinoIcons.xmark,
                            size: 17,
                            color: _foreground,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _JamSetupSegments(
                create: _create,
                onChanged: _busy ? null : _selectMode,
              ),
              const SizedBox(height: AppSpacing.xl),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 34,
                    height: 1.08,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                _create
                    ? 'Create a room and invite friends.'
                    : 'Enter a friend’s invite link.',
                style: const TextStyle(fontSize: 17, color: _setupSecondary),
              ),
              SizedBox(height: _create ? AppSpacing.xl : AppSpacing.md),
              DecoratedBox(
                decoration: _setupGlass(AppRadii.cardRadius),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_create) ...[
                      _JamSetupField(
                        label: 'Invite link',
                        error:
                            _clipboardError ??
                            (_url.text.trim().isNotEmpty && invite == null
                                ? 'Paste a valid Musii Jam invite link.'
                                : null),
                        field: CupertinoTextField(
                          controller: _url,
                          focusNode: _inviteFocus,
                          decoration: null,
                          padding: _setupFieldPadding,
                          style: _setupFieldStyle,
                          placeholder: 'Paste invite link',
                          placeholderStyle: _setupFieldStyle.copyWith(
                            color: _setupSecondary,
                          ),
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.next,
                          onEditingComplete: _nameFocus.requestFocus,
                          autocorrect: false,
                          enableSuggestions: false,
                          enabled: !_busy,
                          onChanged: _inviteChanged,
                        ),
                        trailing: CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(44),
                          onPressed: _busy ? null : _paste,
                          child: DecoratedBox(
                            decoration: _setupGlass(
                              _setupCapsule,
                              raised: true,
                            ),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: 6,
                              ),
                              child: Text(
                                'Paste',
                                style: TextStyle(
                                  color: _foreground,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: AppSpacing.horizontalMd,
                        child: SizedBox(
                          height: 1,
                          child: ColoredBox(color: Color(0x28F1DFFB)),
                        ),
                      ),
                    ],
                    if (profile != null)
                      _setupProfileSummary(profile)
                    else if (restoring)
                      Padding(
                        padding: _setupFieldPadding,
                        child: Semantics(
                          label: 'Loading Musii profile',
                          child: const CupertinoActivityIndicator(),
                        ),
                      )
                    else if (!needsSignIn)
                      _JamSetupField(
                        label: 'Display name',
                        error: _name.text.isNotEmpty ? validation : null,
                        field: CupertinoTextField(
                          controller: _name,
                          focusNode: _nameFocus,
                          decoration: null,
                          padding: _setupFieldPadding,
                          style: _setupFieldStyle,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.nickname],
                          enabled: !_busy,
                          onChanged: _nameChanged,
                        ),
                      ),
                  ],
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: _JamSetupError(error),
                ),
              SizedBox(height: _create ? AppSpacing.xxl : AppSpacing.lg),
              if (needsSignIn && account != null) ...[
                const Text('Sign in to use your existing Musii account.'),
                CupertinoButton.filled(
                  onPressed: () => showMusiiProfileForm(
                    context,
                    account,
                    ProfileOperation.signIn,
                  ),
                  child: const Text('Sign In'),
                ),
                CupertinoButton(
                  onPressed: _chooseNewProfile,
                  child: const Text('Use a New Profile'),
                ),
              ] else
                Semantics(
                  enabled: canSubmit,
                  child: CupertinoButton.filled(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    minimumSize: const Size.fromHeight(54),
                    borderRadius: const BorderRadius.all(Radius.circular(24)),
                    color: _setupAction,
                    disabledColor: _submitting ? _setupAction : _setupDisabled,
                    pressedOpacity: 1,
                    onPressed: canSubmit ? _submit : null,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: _submitting ? 0 : 1,
                          child: Text(
                            action,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: canSubmit
                                  ? CupertinoColors.white
                                  : const Color(0xFFE2D7E9),
                            ),
                          ),
                        ),
                        if (_submitting)
                          Semantics(
                            label: _create ? 'Creating room' : 'Joining room',
                            liveRegion: true,
                            child: const CupertinoActivityIndicator(
                              color: CupertinoColors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedPadding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        duration: media.disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return CupertinoTheme(
              data: const CupertinoThemeData(
                brightness: Brightness.dark,
                primaryColor: _accent,
                textTheme: CupertinoTextThemeData(textStyle: _bodyStyle),
              ),
              child: ListenableBuilder(
                listenable: jam,
                builder: (context, _) {
                  if (widget.activeRoomId != null &&
                      jam.activeRoomId != widget.activeRoomId) {
                    final route = ModalRoute.of(context);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && route?.isCurrent == true) {
                        route!.navigator!.pop();
                      }
                    });
                    return const SizedBox.shrink();
                  }
                  final joined = jam.joined;
                  final available = math.max(
                    0.0,
                    constraints.maxHeight - media.padding.top,
                  );
                  final height = joined
                      ? math.min(media.size.height * .80, available)
                      : available;
                  return ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: height,
                      minHeight: joined ? height : 0,
                    ),
                    child: SizedBox(
                      width: math.min(560, constraints.maxWidth),
                      child: joined
                          ? _JamSurface(
                              child: _JamRoom(
                                key: ValueKey(jam.roomId),
                                jam: jam,
                                room: jam.snapshot,
                                editable:
                                    jam.controlsPlayback &&
                                    jam.snapshot?.supportsQueueEdits == true,
                                incomingInvite:
                                    _invite != null &&
                                    _invite!.roomId != jam.roomId,
                                onLeave: _leave,
                                onRemoveGuest: _removeGuest,
                              ),
                            )
                          : jam.account == null
                          ? _setup(context)
                          : ListenableBuilder(
                              listenable: jam.account!,
                              builder: (context, _) => _setup(context),
                            ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

const _setupAction = Color(0xFFC91C62);
const _setupDisabled = Color(0xFF514162);
const _setupSecondary = Color(0xFFD7C3E6);
const _setupCapsule = BorderRadius.all(Radius.circular(AppRadii.circular));
const _setupFieldStyle = TextStyle(fontSize: 18, color: _foreground);
const _setupFieldPadding = EdgeInsets.only(top: 2, bottom: 4);

BoxDecoration _setupGlass(BorderRadius radius, {bool raised = false}) {
  return BoxDecoration(
    borderRadius: radius,
    border: Border.all(
      color: raised ? const Color(0x80E6D4FF) : const Color(0x42E6BDF2),
    ),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: raised
          ? const [Color(0x77EED8FF), Color(0x3D9BA4E6)]
          : const [Color(0x32EEB8E7), Color(0x2498A2DF)],
    ),
  );
}

class _JamSetupSurface extends StatelessWidget {
  const _JamSetupSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(top: Radius.circular(36));
    final useBlur = !kIsWeb && !MediaQuery.highContrastOf(context);
    final panel = Container(
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: const Color(0x7CD3B2F9)),
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color(0xBE35418B),
            Color(0x60221F53),
            Color(0xAF451D53),
            Color(0x80321842),
          ],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-1.02, -.96),
            radius: .90,
            colors: [Color(0xC68E2A5D), Color(0x008E2A5D)],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(1.02, 1.12),
              radius: 1.06,
              colors: [Color(0xE0A81C67), Color(0x5535287A), Color(0x0035287A)],
              stops: [0, .54, 1],
            ),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(.14, .20),
                radius: .78,
                colors: [Color(0x70583894), Color(0x00583894)],
              ),
            ),
            child: DefaultTextStyle(style: _bodyStyle, child: child),
          ),
        ),
      ),
    );
    final tintedPanel = ColoredBox(
      color: useBlur ? const Color(0xD91A1937) : const Color(0xFF1A1937),
      child: panel,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        systemNavigationBarColor: CupertinoColors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: useBlur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: tintedPanel,
              )
            : tintedPanel,
      ),
    );
  }
}

class _JamSetupSegments extends StatelessWidget {
  const _JamSetupSegments({required this.create, required this.onChanged});

  final bool create;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: _setupGlass(_setupCapsule),
      child: Row(
        children: [
          for (final (value, label) in [(true, 'Start'), (false, 'Join')])
            Expanded(
              child: Semantics(
                selected: create == value,
                enabled: onChanged != null,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size.fromHeight(44),
                  onPressed: onChanged == null ? null : () => onChanged!(value),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 5,
                    ),
                    decoration: create == value
                        ? _setupGlass(_setupCapsule, raised: true)
                        : null,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        color: create == value ? _foreground : _setupSecondary,
                        fontWeight: create == value
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _JamSetupField extends StatelessWidget {
  const _JamSetupField({
    required this.label,
    required this.field,
    this.error,
    this.trailing,
  });

  final String label;
  final CupertinoTextField field;
  final String? error;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    label: label,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: field.enabled == false
                          ? null
                          : field.focusNode?.requestFocus,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ExcludeSemantics(
                              child: Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: _setupSecondary,
                                ),
                              ),
                            ),
                            field,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.xs),
                trailing!,
              ],
            ],
          ),
          if (error != null) _JamSetupError(error!),
        ],
      ),
    );
  }
}

class _JamSetupError extends StatelessWidget {
  const _JamSetupError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: const TextStyle(fontSize: 14, color: Color(0xFFFFB9D1)),
      ),
    );
  }
}
