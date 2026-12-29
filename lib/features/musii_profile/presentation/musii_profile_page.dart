import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import '../../../core/constants/app_constants.dart';
import '../data/musii_account_controller.dart';
import '../domain/musii_profile.dart';
import 'musii_avatar.dart';
import 'musii_profile_form.dart';
import 'profile_crop_page.dart';

class MusiiProfilePage extends StatefulWidget {
  const MusiiProfilePage({
    super.key,
    required this.account,
    required this.leaveJam,
    required this.jamNotice,
  });

  final MusiiAccountController? account;
  final Future<bool> Function() leaveJam;
  final String? Function() jamNotice;

  @override
  State<MusiiProfilePage> createState() => _MusiiProfilePageState();
}

enum _PictureAction { gallery, camera, remove }

class _MusiiProfilePageState extends State<MusiiProfilePage> {
  final _picker = ImagePicker();
  final _pendingName = TextEditingController();
  String? _error;
  Uint8List? _uploadRetry;
  String? _uploadOwner;
  bool _picking = false;
  bool _signingOut = false;

  MusiiAccountController? get _account => widget.account;

  @override
  void initState() {
    super.initState();
    final platform = ImagePickerPlatform.instance;
    if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
    unawaited(_account?.refresh(force: true));
    if (defaultTargetPlatform == TargetPlatform.android) {
      unawaited(_recoverSelection());
    }
  }

  @override
  void dispose() {
    _pendingName.dispose();
    super.dispose();
  }

  Future<void> _replaceInvalidName() async {
    final error = validateProfileName(_pendingName.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _error = null);
    await _account?.retrySetup(replacementName: _pendingName.text);
  }

  Future<void> _recoverSelection() async {
    try {
      await _account?.restore();
      final profile = _account?.profile;
      final owner = profile?.userId;
      if (owner == null || !mounted || _picking) return;
      final lost = await _picker.retrieveLostData();
      if (!mounted || _picking || owner != _account?.profile?.userId) return;
      if (lost.files?.firstOrNull case final picked?) {
        setState(() => _picking = true);
        try {
          await _crop(picked, owner, profile!.avatarRevision);
        } finally {
          if (mounted) setState(() => _picking = false);
        }
      } else if (lost.exception != null) {
        setState(
          () =>
              _error = 'Could not restore the selected photo. Choose it again.',
        );
      }
    } on Exception {
      // On a fresh launch the picker may have nothing to restore.
    }
  }

  Future<void> _crop(XFile selected, String owner, int revision) async {
    final image = await decodeProfilePhoto(selected);
    try {
      if (!mounted || _account?.profile?.userId != owner) return;
      final cropped = await Navigator.of(context, rootNavigator: true)
          .push<Uint8List>(
            CupertinoPageRoute(builder: (_) => ProfileCropPage(image: image)),
          );
      if (cropped != null && mounted && _account?.profile?.userId == owner) {
        await _upload(cropped, owner, revision);
      }
    } finally {
      image.dispose();
    }
  }

  Future<void> _upload(Uint8List bytes, String owner, int revision) async {
    if (_account?.profile?.userId != owner || _account!.busy) return;
    setState(() {
      _uploadRetry = null;
      _error = null;
    });
    final failure = await _account!.submit(
      ProfileOperation.avatar,
      image: bytes,
      expectedUserId: owner,
      data: {'avatarRevision': revision},
    );
    if (failure?.technicalDetails == 'PROFILE_CHANGED') {
      await _account?.refresh(force: true);
    }
    if (!mounted || _account?.profile?.userId != owner) return;
    setState(() {
      _error = failure?.message;
      _uploadRetry = failure == null ? null : bytes;
      _uploadOwner = failure == null ? null : owner;
    });
  }

  Future<void> _pictures(MusiiProfile profile) async {
    if (_picking || _account!.busy) return;
    setState(() {
      _picking = true;
      _error = null;
      _uploadRetry = null;
    });
    try {
      final action = await showCupertinoModalPopup<_PictureAction>(
        context: context,
        builder: (context) => CupertinoActionSheet(
          actions: [
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, _PictureAction.gallery),
              child: const Text('Choose from Gallery'),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, _PictureAction.camera),
              child: const Text('Take Photo'),
            ),
            if (profile.hasAvatar)
              CupertinoActionSheetAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.pop(context, _PictureAction.remove),
                child: const Text('Remove Profile Picture'),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ),
      );
      if (!mounted ||
          action == null ||
          profile.userId != _account?.profile?.userId) {
        return;
      }
      if (action == _PictureAction.remove) {
        final failure = await _account!.submit(
          ProfileOperation.removeAvatar,
          expectedUserId: profile.userId,
          data: {'avatarRevision': profile.avatarRevision},
        );
        if (failure?.technicalDetails == 'PROFILE_CHANGED') {
          await _account?.refresh(force: true);
        }
        if (mounted) setState(() => _error = failure?.message);
        return;
      }
      final picked = await _picker.pickImage(
        source: action == _PictureAction.gallery
            ? ImageSource.gallery
            : ImageSource.camera,
        maxWidth: 1800,
        maxHeight: 1800,
        requestFullMetadata: false,
      );
      if (picked != null && mounted) {
        await _crop(picked, profile.userId, profile.avatarRevision);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.code.contains('access')
              ? 'Camera access was denied. Allow access in device settings or choose a photo from the gallery.'
              : 'Could not open the selected photo. Try another photo.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Could not process the photo. Choose a different image.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _edit(ProfileOperation operation) => showMusiiProfileForm(
    context,
    _account!,
    operation,
    leaveJam: widget.leaveJam,
    jamNotice: widget.jamNotice(),
  );

  Future<void> _signOut(MusiiProfile profile) async {
    if (_signingOut) return;
    final notice = widget.jamNotice();
    final action = await showCupertinoDialog<String>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Sign Out of Musii?'),
        content: Text(
          [
            profile.hasPassword
                ? 'You can sign back in with your username and password.'
                : "You haven't set a password. If you sign out, you may permanently lose access to this Musii account.",
            ?notice,
          ].join('\n\n'),
        ),
        actions: [
          if (!profile.hasPassword)
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context, 'password'),
              child: const Text('Set Password'),
            ),
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, 'sign-out'),
            child: Text(profile.hasPassword ? 'Sign Out' : 'Sign Out Anyway'),
          ),
        ],
      ),
    );
    if (!mounted ||
        action == null ||
        _account?.profile?.userId != profile.userId) {
      return;
    }
    if (action == 'password') {
      await _edit(ProfileOperation.password);
      return;
    }
    setState(() {
      _signingOut = true;
      _error = null;
    });
    try {
      if (!await widget.leaveJam()) {
        if (mounted) {
          setState(
            () =>
                _error = 'The Jam could not confirm that you left. Try again.',
          );
        }
        return;
      }
      final failure = await _account!.submit(
        ProfileOperation.signOut,
        expectedUserId: profile.userId,
      );
      if (mounted) {
        setState(() {
          _error = failure?.message;
          _uploadRetry = null;
          _uploadOwner = null;
        });
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Widget _header(MusiiProfile profile, bool busy) => Column(
    children: [
      Stack(
        alignment: AlignmentDirectional.bottomEnd,
        children: [
          MusiiAvatar(
            displayName: profile.displayName,
            profile: profile,
            size: 144,
            image: profile.hasAvatar
                ? _account!.repository.avatarUri(profile)
                : null,
            headers: _account!.avatarHeaders,
            label: 'Profile picture',
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(44),
            borderRadius: BorderRadius.circular(24),
            color: CupertinoTheme.of(context).primaryColor,
            onPressed: busy ? null : () => _pictures(profile),
            child: Semantics(
              label: 'Choose a profile picture',
              child: const Icon(
                CupertinoIcons.camera,
                color: CupertinoColors.white,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        profile.displayName,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        '@${profile.username}',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 17,
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
      CupertinoButton(
        onPressed: busy ? null : () => _pictures(profile),
        child: const Text(
          'Change Profile Picture',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );

  Widget _section(String label, List<Widget> rows, {String? footer}) =>
      CupertinoListSection.insetGrouped(
        margin: const EdgeInsets.fromLTRB(0, 8, 0, 20),
        backgroundColor: const Color(0x00000000),
        decoration: BoxDecoration(
          color: CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
            context,
          ),
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        header: Semantics(header: true, child: Text(label)),
        footer: footer == null ? null : Text(footer),
        children: rows,
      );

  Widget _row(
    IconData icon,
    String label,
    VoidCallback? tap, {
    String? value,
    bool destructive = false,
  }) => CupertinoListTile.notched(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    leading: Icon(icon, size: 22),
    title: LayoutBuilder(
      builder: (context, constraints) {
        final title = Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: destructive
                ? CupertinoColors.destructiveRed.resolveFrom(context)
                : null,
          ),
        );
        if (value == null) return title;
        final detail = Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
          ),
        );
        if (constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(245)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, detail],
          );
        }
        return Row(
          children: [
            Expanded(flex: 3, child: title),
            const SizedBox(width: AppSpacing.sm),
            Flexible(flex: 2, child: detail),
          ],
        );
      },
    ),
    trailing: const CupertinoListTileChevron(),
    onTap: tap,
  );

  List<Widget> _content() {
    final account = _account;
    final profile = account?.profile;
    final updating = _signingOut || account?.busy == true;
    final busy = _picking || updating;
    final error = _error ?? account?.problem?.message;
    return [
      if (account?.restoring == true)
        Center(
          child: Semantics(
            label: 'Loading Musii profile',
            child: const CupertinoActivityIndicator(),
          ),
        )
      else if (profile == null) ...[
        const Center(child: MusiiAvatar(displayName: '', size: 86)),
        const SizedBox(height: AppSpacing.md),
        Text(
          account?.setupPending == true
              ? 'Account setup pending'
              : 'You’re signed out',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          account?.setupPending == true
              ? 'Your Jam can continue while Musii sets up your account.'
              : 'Musii creates a profile when you start or join a Jam. Sign in here if you already have an account.',
          textAlign: TextAlign.center,
        ),
        if (account == null || account.supported == false)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              'Musii Profile is unavailable on this Jam service.',
              textAlign: TextAlign.center,
            ),
          ),
        if (account != null) ...[
          const SizedBox(height: AppSpacing.lg),
          CupertinoButton.filled(
            onPressed: busy || account.supported == false
                ? null
                : () => _edit(ProfileOperation.signIn),
            child: const Text('Sign In'),
          ),
          if (account.setupPending &&
              account.problem?.technicalDetails == 'INVALID_NAME') ...[
            const SizedBox(height: AppSpacing.md),
            CupertinoTextField(
              controller: _pendingName,
              placeholder: 'Choose a valid display name',
            ),
            CupertinoButton(
              onPressed: busy ? null : _replaceInvalidName,
              child: const Text('Save Display Name'),
            ),
          ] else if (account.setupPending)
            CupertinoButton(
              onPressed: busy ? null : account.retrySetup,
              child: const Text('Retry Account Setup'),
            ),
        ],
      ] else ...[
        _header(profile, busy),
        _section('PROFILE', [
          _row(
            CupertinoIcons.person,
            'Display Name',
            busy ? null : () => _edit(ProfileOperation.displayName),
            value: profile.displayName,
          ),
          _row(
            CupertinoIcons.at,
            'Username',
            busy ? null : () => _edit(ProfileOperation.username),
            value: '@${profile.username}',
          ),
        ]),
        _section(
          'SECURITY',
          [
            _row(
              CupertinoIcons.lock,
              profile.hasPassword ? 'Change Password' : 'Set Password',
              busy ? null : () => _edit(ProfileOperation.password),
              value: profile.hasPassword ? 'Set' : 'Not set',
            ),
          ],
          footer: profile.hasPassword
              ? null
              : 'Set a password to sign in on another device.',
        ),
        _section('ACCOUNT', [
          _row(
            CupertinoIcons.square_arrow_right,
            'Sign Out',
            busy ? null : () => _signOut(profile),
          ),
          _row(
            CupertinoIcons.trash,
            'Delete Account',
            busy ? null : () => _edit(ProfileOperation.delete),
            destructive: true,
          ),
        ]),
      ],
      if (updating)
        Center(
          child: Semantics(
            liveRegion: true,
            label: 'Updating Musii profile',
            child: const CupertinoActivityIndicator(),
          ),
        ),
      if (error != null)
        Semantics(
          liveRegion: true,
          child: Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: CupertinoColors.destructiveRed.resolveFrom(context),
            ),
          ),
        ),
      if (_uploadRetry case final bytes?
          when _uploadOwner == profile?.userId && profile != null)
        CupertinoButton(
          onPressed: busy
              ? null
              : () => _upload(bytes, profile.userId, profile.avatarRevision),
          child: const Text('Retry Upload'),
        )
      else if (error != null && account != null)
        CupertinoButton(
          onPressed: busy ? null : () => account.refresh(force: true),
          child: const Text('Refresh Profile'),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final contents = KeyedSubtree(
      child: _account == null
          ? Column(children: _content())
          : ListenableBuilder(
              listenable: _account!,
              builder: (_, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _content(),
              ),
            ),
    );
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Musii Profile'),
        previousPageTitle: 'Settings',
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xxl,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: contents,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
