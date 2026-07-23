/// Username rules (same as Textify): lowercase letters, digits, dot and
/// underscore only, 3–20 chars, no spaces. Returns an error string to show, or
/// null when valid.
String? validateUsername(String raw) {
  final name = raw.trim();
  if (name.isEmpty) return 'pick a username';
  if (name.length < 3) return 'at least 3 characters';
  if (name.length > 20) return 'at most 20 characters';
  if (!RegExp(r'^[a-z0-9._]+$').hasMatch(name)) {
    return 'use a–z, 0–9, dot or underscore';
  }
  return null;
}
