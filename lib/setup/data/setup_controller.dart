import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/local/prefs.dart';

/// The app's setup state. Replaces Textify's Firebase-derived auth-status enum
/// with a single locally-persisted flag plus the chosen username.
@immutable
class SetupState {
  const SetupState({required this.hasCompletedSetup, this.username});

  final bool hasCompletedSetup;
  final String? username;

  SetupState copyWith({bool? hasCompletedSetup, String? username}) => SetupState(
        hasCompletedSetup: hasCompletedSetup ?? this.hasCompletedSetup,
        username: username ?? this.username,
      );
}

/// Reads/writes the setup flag + username and exposes them reactively so the
/// router redirects when they change.
class SetupController extends Notifier<SetupState> {
  @override
  SetupState build() {
    final prefs = ref.read(appPrefsProvider);
    return SetupState(
      hasCompletedSetup: prefs.hasCompletedSetup,
      username: prefs.username,
    );
  }

  /// Finish first-launch setup: persist the username and flip the flag.
  Future<void> complete(String username) async {
    await ref.read(appPrefsProvider).completeSetup(username);
    state = SetupState(hasCompletedSetup: true, username: username);
  }

  /// Change username later (Settings) — local-only, instant, no uniqueness check.
  Future<void> changeUsername(String username) async {
    await ref.read(appPrefsProvider).setUsername(username);
    state = state.copyWith(username: username);
  }

  /// Wipe local prefs and drop back to the un-set-up state (Settings → clear data).
  Future<void> clearAll() async {
    await ref.read(appPrefsProvider).clear();
    state = const SetupState(hasCompletedSetup: false, username: null);
  }
}

final setupProvider =
    NotifierProvider<SetupController, SetupState>(SetupController.new);

/// The local identity for the whole app — the equivalent of Textify's
/// `currentUidProvider`. Null only before setup completes.
final currentUsernameProvider =
    Provider<String?>((ref) => ref.watch(setupProvider).username);
