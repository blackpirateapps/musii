import 'package:flutter/cupertino.dart';

import '../../../core/services/url_launcher_service.dart';
import '../data/listenbrainz_api.dart';

Future<void> openListenBrainzItem(
  BuildContext context,
  ListenBrainzQuery query, {
  String? mbid,
}) async {
  final opened = await const DefaultUrlLauncherService().launch(
    mbid == null
        ? listenBrainzSearchUrl(query)
        : listenBrainzItemUrl(query.type, mbid),
  );
  if (!opened && context.mounted) {
    await showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        content: const Text('Could not open ListenBrainz.'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
