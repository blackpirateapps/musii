import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/url_launcher_service.dart';
import '../data/listenbrainz_api.dart';
import 'listenbrainz_providers.dart';

class ListenBrainzSettingsPage extends ConsumerStatefulWidget {
  const ListenBrainzSettingsPage({super.key});

  @override
  ConsumerState<ListenBrainzSettingsPage> createState() =>
      _ListenBrainzSettingsPageState();
}

class _ListenBrainzSettingsPageState
    extends ConsumerState<ListenBrainzSettingsPage> {
  final _token = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _connect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final connected = await ref
          .read(listenBrainzRepositoryProvider)
          .connect(_token.text);
      if (!mounted) return;
      if (connected) {
        _token.clear();
        FocusScope.of(context).unfocus();
      } else {
        _error = 'Enter a valid user token from your ListenBrainz settings.';
      }
    } on ListenBrainzApiFailure catch (error) {
      _error = error.needsToken
          ? 'Enter a valid user token from your ListenBrainz settings.'
          : 'ListenBrainz is unavailable. Try again in a moment.';
    } catch (_) {
      _error = 'Could not connect to ListenBrainz. Try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(listenBrainzRepositoryProvider).disconnect();
    } catch (_) {
      _error = 'Could not disconnect ListenBrainz. Try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(Uri uri) async {
    final opened = await const DefaultUrlLauncherService().launch(uri);
    if (!opened && mounted) {
      setState(() => _error = 'Could not open ListenBrainz.');
    }
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(listenBrainzAccountProvider);
    final account = status.value;
    final connected = account != null && !account.needsReconnect;
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('ListenBrainz')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            if (status.isLoading)
              const Center(child: CupertinoActivityIndicator())
            else if (connected)
              CupertinoListSection.insetGrouped(
                children: [
                  CupertinoListTile(
                    title: Text('Connected as @${account.username}'),
                    subtitle: const Text('Automatic listen submission'),
                  ),
                  CupertinoListTile(
                    title: const Text('View listening history'),
                    trailing: const Icon(CupertinoIcons.arrow_up_right_square),
                    onTap: () => _open(
                      Uri(
                        scheme: 'https',
                        host: 'listenbrainz.org',
                        pathSegments: ['user', account.username, ''],
                      ),
                    ),
                  ),
                ],
              )
            else ...[
              CupertinoListSection.insetGrouped(
                header: Text(
                  account != null
                      ? 'Reconnect @${account.username}'
                      : 'Connect your account',
                ),
                footer: const Text(
                  'Musii sends Now Playing updates and saves eligible listens '
                  'for upload when you’re offline.',
                ),
                children: [
                  CupertinoListTile(
                    title: const Text('Get your user token'),
                    trailing: const Icon(CupertinoIcons.arrow_up_right_square),
                    onTap: () =>
                        _open(Uri.https('listenbrainz.org', '/settings/')),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: CupertinoTextField(
                      controller: _token,
                      placeholder: 'ListenBrainz user token',
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _connect(),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: CupertinoButton.filled(
                  onPressed: _busy ? null : _connect,
                  child: _busy
                      ? const CupertinoActivityIndicator()
                      : Text(account != null ? 'Reconnect' : 'Connect'),
                ),
              ),
            ],
            if (account != null)
              CupertinoButton(
                onPressed: _busy ? null : _disconnect,
                child: const Text(
                  'Disconnect',
                  style: TextStyle(color: CupertinoColors.destructiveRed),
                ),
              ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  error,
                  style: const TextStyle(color: CupertinoColors.destructiveRed),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
