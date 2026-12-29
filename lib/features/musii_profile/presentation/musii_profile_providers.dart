import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/secure_credential_store.dart';
import '../../jam/domain/jam_protocol.dart' show jamBaseUrl;
import '../data/musii_account_controller.dart';
import '../data/musii_profile_api.dart';
import 'musii_avatar.dart';

final musiiAccountProvider = Provider<MusiiAccountController?>((ref) {
  final url = jamBaseUrl;
  if (url == null) return null;
  final account = MusiiAccountController(
    MusiiProfileApi(url),
    ref.watch(secureCredentialStoreProvider),
    storageScope: url.origin,
  );
  account.onAvatarDiscard = (profile, token) {
    unawaited(
      PrivateMusiiAvatarImage(
        account.repository.avatarUri(profile).toString(),
        headers: {'Authorization': 'Bearer $token'},
      ).evict(),
    );
  };
  ref.onDispose(account.dispose);
  unawaited(account.restore());
  return account;
});
