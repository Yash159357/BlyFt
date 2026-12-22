import 'package:blyft/controller/network/api_client.dart';

/// One piece of evidence behind a credibility score. [code] picks the
/// localized wording (see credibility.dart); [text] is the server's English.
class VerificationReason {
  const VerificationReason({
    required this.code,
    required this.text,
    this.params = const {},
    this.url,
  });

  final String code;
  final String text;
  final Map<String, String> params;
  final String? url;

  factory VerificationReason.fromJson(Map<String, dynamic> j) {
    final raw = j['params'];
    return VerificationReason(
      code: j['code'] as String? ?? '',
      text: j['text'] as String? ?? '',
      params: {
        if (raw is Map)
          for (final e in raw.entries)
            if (e.value != null) '${e.key}': '${e.value}',
      },
      url: j['url'] as String?,
    );
  }
}

/// A professional fact-check linked to the story.
class VerificationFactCheck {
  const VerificationFactCheck({
    required this.publisher,
    required this.verdict,
    required this.claim,
    required this.url,
    this.rating,
  });

  final String publisher;

  /// false | misleading | unproven | true
  final String verdict;
  final String claim;
  final String url;
  final String? rating;

  factory VerificationFactCheck.fromJson(Map<String, dynamic> j) =>
      VerificationFactCheck(
        publisher: j['publisher'] as String? ?? '',
        verdict: j['verdict'] as String? ?? 'unproven',
        claim: j['claim'] as String? ?? '',
        url: j['url'] as String? ?? '',
        rating: j['rating'] as String?,
      );
}

/// "How we checked" for one article (`GET /verify/articles/:id`).
class Verification {
  const Verification({
    required this.score,
    required this.label,
    required this.level,
    this.reasons = const [],
    this.factChecks = const [],
  });

  final int score;
  final String label;
  final String level;
  final List<VerificationReason> reasons;
  final List<VerificationFactCheck> factChecks;

  static Verification? fromJson(dynamic j) {
    if (j is! Map<String, dynamic> || j['score'] is! num) return null;
    List<Map<String, dynamic>> list(Object? v) =>
        v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];
    return Verification(
      score: (j['score'] as num).round(),
      label: j['label'] as String? ?? 'medium',
      level: j['level'] as String? ?? 'basic',
      reasons: list(j['reasons']).map(VerificationReason.fromJson).toList(),
      factChecks:
          list(j['factChecks'])
              .map(VerificationFactCheck.fromJson)
              .where((f) => f.url.isNotEmpty)
              .toList(),
    );
  }
}

class VerificationRepository {
  VerificationRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Null when the backend has no score for it (or scores are switched off).
  /// Throws [ApiNetworkException] or [StateError] on failure.
  Future<Verification?> forArticle(String articleId) async {
    final r = await _client.get(
      '/verify/articles/${Uri.encodeComponent(articleId)}',
      auth: false,
    );
    if (!r.ok) throw StateError(r.message ?? 'Request failed');
    final data = r.data is Map<String, dynamic> ? r.data['data'] : null;
    return Verification.fromJson(
      data is Map<String, dynamic> ? data['verification'] : null,
    );
  }
}
