import 'package:blyft/controller/network/api_client.dart';

List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];
String _s(Object? v) => v is String ? v : '';
String? _opt(Object? v) => v is String && v.isNotEmpty ? v : null;
int _i(Object? v) => v is num ? v.round() : 0;
DateTime? _date(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// One story waiting for the team (`GET /verify/review/queue`).
class ReviewItem {
  const ReviewItem({
    required this.id,
    required this.title,
    required this.sourceCount,
    required this.reports,
    required this.why,
    this.score,
    this.label,
    this.lastSeen,
  });

  final String id;
  final String title;
  final int sourceCount;
  final int reports;

  /// reported | disputed | unconfirmed | factchecked | wide_low
  final List<String> why;
  final int? score;
  final String? label;
  final DateTime? lastSeen;

  factory ReviewItem.fromJson(Map<String, dynamic> j) => ReviewItem(
    id: _s(j['id']),
    title: _s(j['title']),
    sourceCount: _i(j['sourceCount']),
    reports: _i(j['reports']),
    why:
        (j['why'] is List ? j['why'] as List : const [])
            .whereType<String>()
            .toList(),
    score: j['score'] is num ? (j['score'] as num).round() : null,
    label: _opt(j['label']),
    lastSeen: _date(j['lastSeen']),
  );
}

class ReviewClaim {
  const ReviewClaim({
    required this.text,
    this.note,
    this.updated = false,
    this.supports = 0,
    this.contradicts = 0,
  });
  final String text;
  final String? note;
  final bool updated;
  final int supports;
  final int contradicts;
}

class ReviewFactCheck {
  const ReviewFactCheck({
    required this.publisher,
    required this.verdict,
    required this.claim,
    required this.url,
    required this.relation,
    this.rating,
  });
  final String publisher;
  final String verdict;
  final String claim;
  final String url;

  /// same | debunks | related
  final String relation;
  final String? rating;
}

class ReviewArticle {
  const ReviewArticle({
    required this.title,
    required this.source,
    required this.url,
    this.publishedAt,
  });
  final String title;
  final String source;
  final String url;
  final DateTime? publishedAt;
}

class ReviewReport {
  const ReviewReport({
    required this.reason,
    required this.newAccount,
    this.note,
    this.evidenceUrl,
    this.at,
  });
  final String reason;
  final bool newAccount;
  final String? note;
  final String? evidenceUrl;
  final DateTime? at;
}

/// The evidence for one story (`GET /verify/review/stories/:id`).
class ReviewStory {
  const ReviewStory({
    required this.id,
    required this.title,
    this.score,
    this.label,
    this.verdict,
    this.verdictNote,
    this.stakes,
    this.kind,
    this.claims = const [],
    this.factChecks = const [],
    this.articles = const [],
    this.reports = const [],
    this.reportCount = 0,
    this.brigading = false,
  });

  final String id;
  final String title;
  final int? score;
  final String? label;

  /// The team's current verdict, if any.
  final String? verdict;
  final String? verdictNote;
  final String? stakes;
  final String? kind;
  final List<ReviewClaim> claims;
  final List<ReviewFactCheck> factChecks;
  final List<ReviewArticle> articles;
  final List<ReviewReport> reports;
  final int reportCount;
  final bool brigading;

  factory ReviewStory.fromJson(Map<String, dynamic> j) {
    final v =
        j['verification'] is Map<String, dynamic>
            ? j['verification'] as Map<String, dynamic>
            : const <String, dynamic>{};
    final review =
        j['review'] is Map<String, dynamic>
            ? j['review'] as Map<String, dynamic>
            : const <String, dynamic>{};
    final reports =
        j['reports'] is Map<String, dynamic>
            ? j['reports'] as Map<String, dynamic>
            : const <String, dynamic>{};
    return ReviewStory(
      id: _s(j['id']),
      title: _s(j['title']),
      score: v['score'] is num ? (v['score'] as num).round() : null,
      label: _opt(v['label']),
      verdict: _opt(review['verdict']),
      verdictNote: _opt(review['note']),
      stakes: _opt(j['stakes']),
      kind: _opt(j['kind']),
      claims:
          _list(j['claims'])
              .map(
                (c) => ReviewClaim(
                  text: _s(c['text']),
                  note: _opt(c['note']),
                  updated: c['updated'] == true,
                  supports:
                      c['supports'] is List
                          ? (c['supports'] as List).length
                          : 0,
                  contradicts:
                      c['contradicts'] is List
                          ? (c['contradicts'] as List).length
                          : 0,
                ),
              )
              .toList(),
      factChecks:
          _list(j['factChecks'])
              .map(
                (f) => ReviewFactCheck(
                  publisher: _s(f['publisher']),
                  verdict: _s(f['verdict']),
                  claim: _s(f['claim']),
                  url: _s(f['url']),
                  relation: _s(f['relation']),
                  rating: _opt(f['rating']),
                ),
              )
              .toList(),
      articles:
          _list(j['articles'])
              .map(
                (a) => ReviewArticle(
                  title: _s(a['title']),
                  source: _s(a['source']),
                  url: _s(a['url']),
                  publishedAt: _date(a['publishedAt']),
                ),
              )
              .toList(),
      reports:
          _list(reports['items'])
              .map(
                (r) => ReviewReport(
                  reason: _s(r['reason']),
                  newAccount: r['newAccount'] == true,
                  note: _opt(r['note']),
                  evidenceUrl: _opt(r['evidenceUrl']),
                  at: _date(r['at']),
                ),
              )
              .toList(),
      reportCount: _i(reports['count']),
      brigading: reports['brigading'] == true,
    );
  }
}

/// The team's review desk. Every call needs a reviewer account; the server
/// answers 403 otherwise.
class ReviewRepository {
  ReviewRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Whether this account may review. False on any error, so the entry
  /// point simply stays hidden.
  Future<bool> isReviewer() async {
    try {
      final r = await _client.get('/verify/review/access');
      final data =
          r.ok && r.data is Map<String, dynamic> ? r.data['data'] : null;
      return data is Map<String, dynamic> && data['reviewer'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<List<ReviewItem>> queue() async {
    final r = await _client.get('/verify/review/queue');
    if (!r.ok) throw StateError(r.message ?? 'Request failed');
    final data = r.data['data'];
    return _list(
      data is Map<String, dynamic> ? data['stories'] : null,
    ).map(ReviewItem.fromJson).toList();
  }

  Future<ReviewStory> story(String id) async {
    final r = await _client.get(
      '/verify/review/stories/${Uri.encodeComponent(id)}',
    );
    if (!r.ok) throw StateError(r.message ?? 'Request failed');
    return ReviewStory.fromJson(r.data['data'] as Map<String, dynamic>);
  }

  /// Sets the verdict (true | misleading | false | unproven), or removes it
  /// with [clear]. Returns the new score.
  Future<int?> setVerdict(
    String id, {
    String? verdict,
    String? note,
    String? url,
    bool clear = false,
  }) async {
    final r = await _client.post(
      '/verify/review/stories/${Uri.encodeComponent(id)}',
      body:
          clear
              ? {'clear': true}
              : {
                'verdict': verdict,
                if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
                if (url != null && url.trim().isNotEmpty) 'url': url.trim(),
              },
    );
    if (!r.ok) throw StateError(r.message ?? 'Request failed');
    final v = r.data['data']?['verification'];
    return v is Map && v['score'] is num ? (v['score'] as num).round() : null;
  }
}
