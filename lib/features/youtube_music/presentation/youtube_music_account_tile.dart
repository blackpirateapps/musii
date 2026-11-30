import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/error/failures.dart';

class YouTubeMusicAccountTile extends ConsumerStatefulWidget {
  const YouTubeMusicAccountTile({super.key, this.reconnect = false});

  final bool reconnect;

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
    final title = account == null
        ? 'Sign In to YouTube Music'
        : widget.reconnect
        ? 'Sign In Again'
        : account.name;
    return CupertinoListTile(
      leading: const Icon(CupertinoIcons.person_crop_circle),
      title: Text(title),
      trailing: busy
          ? const CupertinoActivityIndicator()
          : const CupertinoListTileChevron(),
      onTap: busy
          ? null
          : account == null || widget.reconnect
          ? () => _changeAccount(signIn: true)
          : () => _showAccountActions(account.name),
    );
  }
}
