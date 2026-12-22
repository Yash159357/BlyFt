/// Initials shown in an avatar when the user has no profile photo: the first
/// letter of up to two words of their name ("Samarth Sharma" -> "SS"), or "?"
/// when the name is empty.
String userInitials(String? name) {
  final words = (name ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  final letters = words.take(2).map((w) => String.fromCharCode(w.runes.first));
  final initials = letters.join().toUpperCase();
  return initials.isEmpty ? '?' : initials;
}
