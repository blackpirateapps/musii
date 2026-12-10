import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DefaultMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../features/jam/domain/jam_protocol.dart';
import '../features/jam/presentation/jam_providers.dart';
import '../features/jam/presentation/jam_sheet.dart';
import '../features/settings/domain/entities/app_theme_mode.dart';
import '../features/youtube_music/domain/youtube_music_link.dart';
import '../features/youtube_music/presentation/youtube_music_song_sharing.dart';
import 'bootstrap/providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class MusiiApp extends ConsumerStatefulWidget {
  const MusiiApp({super.key});

  @override
  ConsumerState<MusiiApp> createState() => _MusiiAppState();
}

class _MusiiAppState extends ConsumerState<MusiiApp>
    with WidgetsBindingObserver {
  bool _openingInvite = false;
  bool _readingSongLink = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    songLinksPlatform.setMethodCallHandler((call) async {
      if (call.method == 'linkAvailable') unawaited(_openSongLink());
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_openSongLink()),
    );
    if (jamBaseUrl != null) {
      jamPlatform.setMethodCallHandler((call) async {
        if (call.method == 'inviteAvailable') unawaited(_openJamInvite());
      });
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_openJamInvite()),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (jamBaseUrl != null) jamPlatform.setMethodCallHandler(null);
    songLinksPlatform.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_openSongLink());
    if (jamBaseUrl == null) return;
    ref.read(jamControllerProvider)?.onNetworkOrVisibilityChange();
    unawaited(_openJamInvite());
  }

  Future<void> _openSongLink() async {
    if (!mounted || _readingSongLink) return;
    _readingSongLink = true;
    String? link;
    try {
      link = await songLinksPlatform.invokeMethod<String>('takeLink');
      if (!mounted || link == null) return;
      final videoId = musiiSongVideoId(link);
      if (videoId != null) {
        final path = '/song/$videoId';
        final current = appRouter.state.uri.path;
        if (current == path) return;
        if (current.startsWith('/song/')) {
          unawaited(appRouter.replace<void>(path));
        } else {
          unawaited(appRouter.push<void>(path));
        }
      }
    } on PlatformException {
      // The song link can still be pasted in Search.
    } on MissingPluginException {
      // This platform does not deliver Android App Links.
    } finally {
      _readingSongLink = false;
      if (link != null && mounted) unawaited(_openSongLink());
    }
  }

  Future<void> _openJamInvite() async {
    if (!mounted || _openingInvite) return;
    final context = rootNavigatorKey.currentContext;
    final jam = ref.read(jamControllerProvider);
    if (context == null || jam == null) return;
    _openingInvite = true;
    var opened = false;
    try {
      final raw = await jamPlatform.invokeMethod<String>('takeInvite');
      if (raw == null || !context.mounted) return;
      final invite = JamInvite.parse(raw, jam.transport.baseUrl);
      if (invite == null) return;
      opened = true;
      await openIncomingJam(context, jam, invite);
    } on PlatformException {
      // Invite paste remains available.
    } on MissingPluginException {
      // Invite paste remains available.
    } finally {
      _openingInvite = false;
      if (opened && mounted) unawaited(_openJamInvite());
    }
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final platformBrightness =
        View.maybeOf(context)?.platformDispatcher.platformBrightness ??
        WidgetsBinding.instance.platformDispatcher.platformBrightness;

    final isDark = switch (themeMode) {
      AppThemeMode.dark => true,
      AppThemeMode.light => false,
      AppThemeMode.system => platformBrightness == Brightness.dark,
    };

    return CupertinoApp.router(
      title: 'Musii',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [DefaultMaterialLocalizations.delegate],
      theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
      routerConfig: appRouter,
    );
  }
}
