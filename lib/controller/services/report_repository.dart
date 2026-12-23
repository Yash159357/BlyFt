import 'package:blyft/controller/network/api_client.dart';

/// Why a reader reports a story (`POST /verify/reports`).
enum ReportReason { fake, misleading, old, other }

/// Outcome of a report, for the message shown to the reader.
enum ReportResult { sent, alreadyReported, tooMany, failed }

class ReportRepository {
  ReportRepository({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<ReportResult> report(String articleId, ReportReason reason) async {
    try {
      final r = await _client.post(
        '/verify/reports',
        body: {'articleId': articleId, 'reason': reason.name},
      );
      if (r.ok) return ReportResult.sent;
      if (r.statusCode == 409) return ReportResult.alreadyReported;
      if (r.statusCode == 429) return ReportResult.tooMany;
      return ReportResult.failed;
    } catch (_) {
      return ReportResult.failed;
    }
  }
}
