import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../setup/data/setup_controller.dart';
import '../domain/app_user.dart';

/// The current user's identity for the chat layer. Mirrors Textify's
/// `currentUidProvider` name so the reused chat UI plugs in unchanged — only
/// here the "uid" is the username.
final currentUidProvider =
    Provider<String?>((ref) => ref.watch(currentUsernameProvider));

/// My own profile. Same shape (`AsyncValue<AppUser?>`) as Textify's Firestore
/// version, but resolved instantly from the username.
final currentUserProfileProvider = StreamProvider<AppUser?>((ref) {
  final username = ref.watch(currentUsernameProvider);
  return Stream.value(username == null ? null : AppUser.fromUsername(username));
});

/// A peer's profile by username. No network lookup — the username is the name.
final userProfileProvider = StreamProvider.family<AppUser?, String>(
  (ref, username) => Stream.value(AppUser.fromUsername(username)),
);
