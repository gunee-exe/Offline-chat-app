import 'package:flutter/foundation.dart';

/// A person in the app. Since there are no accounts, the username *is* the
/// identity — so [id], [username], and [displayName] are all the username by
/// default. Kept AppUser-shaped for parity with Textify's chat UI.
@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.note = '',
    this.photoUrl,
  });

  final String id;
  final String username;
  final String displayName;
  final String note;
  final String? photoUrl;

  /// Build a profile straight from a username (the common case).
  factory AppUser.fromUsername(String username) =>
      AppUser(id: username, username: username, displayName: username);

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'displayName': displayName,
        'note': note,
        if (photoUrl != null) 'photoUrl': photoUrl,
      };

  factory AppUser.fromJson(Map<String, dynamic> m) => AppUser(
        id: (m['id'] ?? '') as String,
        username: (m['username'] ?? '') as String,
        displayName: (m['displayName'] ?? m['username'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        photoUrl: m['photoUrl'] as String?,
      );
}
