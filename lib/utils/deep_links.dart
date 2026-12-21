import 'package:blyft/utils/api_config.dart';

/// Article id from a share link, or null if [uri] isn't one.
///
/// Handles both the web link the backend hands out
/// (`https://<backend>/n/<articleId>`, opened via Android App Links / iOS
/// Universal Links) and the legacy custom scheme (`blyft://share?id=<id>`).
String? sharedArticleId(Uri uri) {
  if (uri.scheme == 'blyft' && uri.host == 'share') {
    final id = uri.queryParameters['id'];
    return _valid(id) ? id : null;
  }
  if ((uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.pathSegments.length == 2 &&
      uri.pathSegments.first == 'n') {
    final id = uri.pathSegments[1];
    return _valid(id) ? id : null;
  }
  return null;
}

bool _valid(String? id) =>
    id != null && RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id);

/// Web share link for an article, used when the backend didn't send one.
String shareUrlForArticle(
  String articleId, {
  String apiBaseUrl = ApiConfig.baseUrl,
}) {
  final api = Uri.parse(apiBaseUrl);
  return api.replace(path: '/n/$articleId', query: null).toString();
}
