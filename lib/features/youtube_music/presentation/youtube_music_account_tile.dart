import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/error/failures.dart';
import '../../library/presentation/widgets/home_surfaces.dart';

class YouTubeMusicAccountTile extends ConsumerStatefulWidget {
  const YouTubeMusicAccountTile({
    super.key,
    this.reconnect = false,
    this.showStatus = false,
    this.manageAccount = false,
  });

  final bool reconnect;
  final bool showStatus;
  final bool manageAccount;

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
    return CupertinoListTile(
      leading: Icon(
        widget.showStatus
            ? CupertinoIcons.play_circle
            : CupertinoIcons.person_crop_circle,
        color: CupertinoTheme.of(context).primaryColor,
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: widget.showStatus && account != null && !reconnect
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
      onTap: busy
          ? null
          : state.hasError && account == null
          ? () => ref.invalidate(youtubeMusicAccountProvider)
          : account == null || (reconnect && !widget.manageAccount)
          ? () => _changeAccount(signIn: true)
          : () => _showAccountActions(account.name),
    );
  }
}
