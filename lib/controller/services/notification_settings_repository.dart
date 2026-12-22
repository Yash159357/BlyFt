import 'package:blyft/controller/network/api_client.dart';

/// Per-user push settings (`GET/PUT /notifications/settings`). Hours are the
/// user's local hours; the server converts with [utcOffsetMin].
class NotificationSettings {
  const NotificationSettings({
    this.breaking = true,
    this.digest = true,
    this.storyUpdates = true,
    this.digestHour = 8,
    this.quietStart = 22,
    this.quietEnd = 7,
    this.maxPerDay = 4,
    this.utcOffsetMin = 330,
  });

  final bool breaking;
  final bool digest;
  final bool storyUpdates;
  final int digestHour;
  final int quietStart;
  final int quietEnd;
  final int maxPerDay;
  final int utcOffsetMin;

  /// Quiet hours are off when start == end (the server never treats it as quiet).
  bool get quietEnabled => quietStart != quietEnd;

  factory NotificationSettings.fromJson(Map<String, dynamic> j) {
    const d = NotificationSettings();
    int hour(Object? v, int fallback) =>
        v is int && v >= 0 && v <= 23 ? v : fallback;
    return NotificationSettings(
      breaking: j['breaking'] is bool ? j['breaking'] as bool : d.breaking,
      digest: j['digest'] is bool ? j['digest'] as bool : d.digest,
      storyUpdates:
          j['storyUpdates'] is bool
              ? j['storyUpdates'] as bool
              : d.storyUpdates,
      digestHour: hour(j['digestHour'], d.digestHour),
      quietStart: hour(j['quietStart'], d.quietStart),
      quietEnd: hour(j['quietEnd'], d.quietEnd),
      maxPerDay: j['maxPerDay'] is int ? j['maxPerDay'] as int : d.maxPerDay,
      utcOffsetMin:
          j['utcOffsetMin'] is int ? j['utcOffsetMin'] as int : d.utcOffsetMin,
    );
  }

  NotificationSettings copyWith({
    bool? breaking,
    bool? digest,
    bool? storyUpdates,
    int? digestHour,
    int? quietStart,
    int? quietEnd,
    int? maxPerDay,
    int? utcOffsetMin,
  }) => NotificationSettings(
    breaking: breaking ?? this.breaking,
    digest: digest ?? this.digest,
    storyUpdates: storyUpdates ?? this.storyUpdates,
    digestHour: digestHour ?? this.digestHour,
    quietStart: quietStart ?? this.quietStart,
    quietEnd: quietEnd ?? this.quietEnd,
    maxPerDay: maxPerDay ?? this.maxPerDay,
    utcOffsetMin: utcOffsetMin ?? this.utcOffsetMin,
  );

  Map<String, dynamic> toJson() => {
    'breaking': breaking,
    'digest': digest,
    'storyUpdates': storyUpdates,
    'digestHour': digestHour,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
    'maxPerDay': maxPerDay,
    'utcOffsetMin': utcOffsetMin,
  };
}

class NotificationSettingsException implements Exception {
  NotificationSettingsException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class NotificationSettingsRepository {
  NotificationSettingsRepository({ApiClient? client}) : _client = client;

  static final NotificationSettingsRepository instance =
      NotificationSettingsRepository();

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  NotificationSettings _parse(ApiResult res, String what) {
    if (!res.ok || res.data is! Map || res.data['data'] is! Map) {
      throw NotificationSettingsException(
        res.message ?? 'Could not $what (${res.statusCode})',
        res.statusCode,
      );
    }
    return NotificationSettings.fromJson(
      res.data['data'] as Map<String, dynamic>,
    );
  }

  Future<NotificationSettings> load() async => _parse(
    await _api.get('/notifications/settings'),
    'load notification settings',
  );

  /// Saves everything, with the device's current UTC offset so hours stay local.
  Future<NotificationSettings> save(
    NotificationSettings s, {
    int? utcOffsetMin,
  }) async {
    final body =
        s
            .copyWith(
              utcOffsetMin:
                  utcOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes,
            )
            .toJson();
    return _parse(
      await _api.put('/notifications/settings', body: body),
      'save',
    );
  }

  /// Sends a test push to this user's devices. Throws with the server message
  /// (not configured / no device / daily limit).
  Future<void> sendTest() async {
    final res = await _api.post('/notifications/test');
    if (!res.ok) {
      throw NotificationSettingsException(
        res.message ?? 'Could not send (${res.statusCode})',
        res.statusCode,
      );
    }
  }
}
