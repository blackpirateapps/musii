import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

const songLinksPlatform = MethodChannel('musii/song_links');

enum _ShareAction { share, copy }

Future<void> showYouTubeSongShare(BuildContext context, Uri link) async {
  final action = await showCupertinoModalPopup<_ShareAction>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: const Text('Share Song'),
      actions: [
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context, _ShareAction.share),
          child: const Text('Share Link'),
        ),
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context, _ShareAction.copy),
          child: const Text('Copy Link'),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  final value = link.toString();
  try {
    switch (action) {
      case _ShareAction.share:
        await songLinksPlatform.invokeMethod<void>('share', value);
      case _ShareAction.copy:
        await Clipboard.setData(ClipboardData(text: value));
    }
  } catch (_) {
    if (!context.mounted) return;
    await showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Could Not Share Song'),
        content: Text(value),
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
