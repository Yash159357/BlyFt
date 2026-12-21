/// Why the personalised feed showed an article ("Because you follow ISRO").
class ArticleReason {
  /// entity | local | trending | similar | topic | source | explore | latest
  final String type;
  final String? label;
  final String text;

  const ArticleReason({required this.type, this.label, required this.text});

  static ArticleReason? fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) return null;
    final text = json['text'];
    if (text is! String || text.isEmpty) return null;
    return ArticleReason(
      type: json['type'] as String? ?? 'latest',
      label: json['label'] as String?,
      text: text,
    );
  }

  Map<String, dynamic> toJson() => {'type': type, 'label': label, 'text': text};
}

class Article {
  /// Our backend's article id (null for articles from other sources/old bookmarks).
  final String? id;
  /// Story cluster id: the same event covered by several outlets.
  final String? storyId;
  final String? category;
  final String? lang;
  /// Set on For You / Trending cards.
  final ArticleReason? reason;
  final String title;
  final String description;
  final String url;
  final String urlToImage;
  final DateTime publishedAt;
  final String sourceName;
  final String author;
  final String content;
  final String timeAgo;
  final String imagePlaceholder;

  Article({
    this.id,
    this.storyId,
    this.category,
    this.lang,
    this.reason,
    required this.title,
    required this.description,
    required this.url,
    required this.urlToImage,
    required this.publishedAt,
    required this.sourceName,
    required this.author,
    required this.content,
    required this.timeAgo,
    this.imagePlaceholder = 'assets/images/news_placeholder.png',
  });

  factory Article.fromJson(Map<String, dynamic> json) {
    final publishedAt = DateTime.parse(json['publishedAt'] ?? DateTime.now().toString());
    
    String? str(dynamic v) => v is String && v.isNotEmpty ? v : null;
    return Article(
      id: str(json['id']) ?? str(json['_id']),
      storyId: str(json['storyId']),
      category: str(json['category']),
      lang: str(json['lang']),
      reason: ArticleReason.fromJson(json['reason']),
      title: json['title'] ?? 'Interesting News',
      description: json['description'] ?? 'Read more about this developing story',
      url: json['url'] ?? '',
      urlToImage: json['urlToImage'] ?? '',
      publishedAt: publishedAt,
      sourceName: json['source'] != null ? json['source']['name'] : json['sourceName'] ?? 'Unknown Source',
      author: json['author'] ?? 'Staff Writer',
      content: json['content'] ?? 'Content not available',
      timeAgo: _getTimeAgo(publishedAt),
    );
  }

   Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (storyId != null) 'storyId': storyId,
      if (category != null) 'category': category,
      if (lang != null) 'lang': lang,
      'title': title,
      'description': description,
      'url': url,
      'urlToImage': urlToImage,
      'publishedAt': publishedAt.toIso8601String(),
      'sourceName': sourceName,
      'author': author,
      'content': content,
      'timeAgo': timeAgo,
    };
  }

  static String _getTimeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    
    return '${(difference.inDays / 7).floor()}w ago';
  }
}

