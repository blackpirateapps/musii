import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/error/failures.dart';
import '../../library/presentation/widgets/home_surfaces.dart';
import '../domain/youtube_music_account.dart';

class YouTubeMusicAccountTile extends ConsumerStatefulWidget {
  const YouTubeMusicAccountTile({
    super.key,
    this.reconnect = false,
    this.showStatus = false,
    this.manageAccount = false,
    this.compact = false,
    this.homeSetup = false,
  });

  final bool reconnect;
  final bool showStatus;
  final bool manageAccount;
  final bool compact;
  final bool homeSetup;

  @override
  ConsumerState<YouTubeMusicAccountTile> createState() =>
      _YouTubeMusicAccountTileState();
}

class _YouTubeMusicAccountTileState
    extends ConsumerState<YouTubeMusicAccountTile> {
  bool _busy = false;

  Future<void> _changeAccount({required bool signIn}) async {
    setState(() => _busy = true);
    try {
      final notifier = ref.read(youtubeMusicAccountProvider.notifier);
      if (signIn) {
        await notifier.signIn();
      } else {
        await notifier.signOut();
      }
    } catch (error) {
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('YouTube Music'),
          content: Text(
            error is AppFailure
                ? error.message
                : 'Could not update your YouTube Music account.',
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAccountActions(String name) async {
    final signIn = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(name),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign In Again'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, false),
            isDestructiveAction: true,
            child: const Text('Sign Out'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (mounted && signIn != null) await _changeAccount(signIn: signIn);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(youtubeMusicAccountProvider);
    final account = state.value;
    final busy = state.isLoading || _busy;
    final expired =
        account != null &&
        identical(ref.watch(youtubeMusicExpiredAccountProvider), account);
    final reconnect = widget.reconnect || expired;
    final title = state.isLoading && account == null
        ? 'Checking YouTube Music account…'
        : state.hasError && account == null
        ? 'Retry YouTube Music account'
        : account == null
        ? 'Sign in to YouTube Music'
        : reconnect
        ? 'Reconnect YouTube Music'
        : account.name;
    final showProfile = widget.showStatus && account != null && !reconnect;
    final action = busy
        ? null
        : state.hasError && account == null
        ? () => ref.invalidate(youtubeMusicAccountProvider)
        : account == null || (reconnect && !widget.manageAccount)
        ? () => _changeAccount(signIn: true)
        : () => _showAccountActions(account.name);
    if (widget.homeSetup) {
      return HomeActionRow(
        icon: busy
            ? const CupertinoActivityIndicator()
            : Image.asset(
                'assets/brands/youtube_music.png',
                width: 26,
                height: 26,
                cacheWidth: (26 * MediaQuery.devicePixelRatioOf(context))
                    .round(),
              ),
        title: title,
        onPressed: action,
      );
    }
    if (widget.compact) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: CupertinoButton(
          minimumSize: const Size.square(48),
          padding: EdgeInsets.zero,
          onPressed: action,
          child: Row(
            children: [
              if (busy) const CupertinoActivityIndicator(),
              if (busy) const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    color: busy
                        ? homeSecondaryColor(context)
                        : homeActionColor(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return CupertinoListTile(
      leadingSize: showProfile ? 36 : 28,
      leading: showProfile
          ? _YouTubeMusicProfileAvatar(account: account)
          : Icon(
              CupertinoIcons.person_crop_circle,
              color: CupertinoTheme.of(context).primaryColor,
            ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: showProfile
          ? Text(
              'Signed in',
              style: TextStyle(color: homeSecondaryColor(context)),
            )
          : null,
      trailing: busy
          ? const CupertinoActivityIndicator()
          : widget.showStatus && account != null
          ? null
          : const CupertinoListTileChevron(),
      onTap: action,
    );
  }
}

class _YouTubeMusicProfileAvatar extends ConsumerWidget {
  const _YouTubeMusicProfileAvatar({required this.account});

  final YouTubeMusicAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoUrl =
        account.photoUrl ??
        ref.watch(youtubeMusicAccountPhotoProvider(account)).value;
    final fallback = ColoredBox(
      color: CupertinoColors.systemGrey5.resolveFrom(context),
      child: Center(
        child: Icon(
          CupertinoIcons.person_fill,
          size: 18,
          color: CupertinoColors.label.resolveFrom(context),
        ),
      ),
    );
    return ExcludeSemantics(
      child: ClipOval(
        child: photoUrl == null
            ? fallback
            : Image.network(
                photoUrl,
                key: ValueKey(account),
                fit: BoxFit.cover,
                cacheWidth: (36 * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class YouTubeMusicHistoryTile extends ConsumerWidget {
  const YouTubeMusicHistoryTile({super.key});

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    try {
      await ref
          .read(youtubeMusicHistoryEnabledProvider.notifier)
          .setEnabled(enabled);
    } catch (_) {
      if (!context.mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Could not save the sync setting'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setting = ref.watch(youtubeMusicHistoryEnabledProvider);
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    final enabled = setting.value ?? false;
    final canChange =
        !setting.isLoading && !setting.hasError && (account != null || enabled);
    return CupertinoListTile(
      title: const Text('Sync with YouTube Music'),
      subtitle: Text(
        setting.hasError
            ? 'Tap to reload this setting'
            : account == null
            ? 'Sign in to sync listens and library changes'
            : 'Sync listens and library changes with your account',
      ),
      onTap: setting.hasError
          ? () => ref.invalidate(youtubeMusicHistoryEnabledProvider)
          : null,
      trailing: CupertinoSwitch(
        value: enabled,
        onChanged: canChange
            ? (enabled) => _setEnabled(context, ref, enabled)
            : null,
      ),
    );
  }
}

final _likesEnabledProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(settingsRepositoryProvider).getYouTubeMusicLikesEnabled(),
  retry: (_, _) => null,
);

class YouTubeMusicLikesTile extends ConsumerStatefulWidget {
  const YouTubeMusicLikesTile({super.key});

  @override
  ConsumerState<YouTubeMusicLikesTile> createState() =>
      _YouTubeMusicLikesTileState();
}

class _YouTubeMusicLikesTileState extends ConsumerState<YouTubeMusicLikesTile> {
  bool _saving = false;

  Future<void> _setEnabled(bool enabled) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .setYouTubeMusicLikesEnabled(enabled);
      if (mounted) ref.invalidate(_likesEnabledProvider);
    } catch (_) {
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Couldn’t Save Like Sync'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final setting = ref.watch(_likesEnabledProvider);
    final account = ref.watch(activeYouTubeMusicAccountProvider);
    final enabled = setting.value ?? false;
    return CupertinoListTile(
      title: const Text('Sync Likes with YouTube Music'),
      subtitle: Text(
        setting.hasError
            ? 'Tap to reload this setting'
            : account == null
            ? 'Sign in to sync song likes'
            : 'Sync future likes and unlikes for YouTube Music songs',
      ),
      onTap: setting.hasError
          ? () => ref.invalidate(_likesEnabledProvider)
          : null,
      trailing: CupertinoSwitch(
        value: enabled,
        onChanged:
            _saving ||
                setting.isLoading ||
                setting.hasError ||
                (account == null && !enabled)
            ? null
            : _setEnabled,
      ),
    );
  }
}
