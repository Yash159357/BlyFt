import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageOption {
  const LanguageOption(this.code, this.name, this.nativeName);
  final String code;
  final String name;
  final String nativeName;
}

class StateOption {
  const StateOption(this.code, this.name);
  final String code;
  final String name;
}

/// What the onboarding / "Your feed" screen can offer (`GET /preferences/options`).
class PreferenceOptions {
  const PreferenceOptions({
    required this.langs,
    required this.states,
    required this.topics,
  });

  final List<LanguageOption> langs;
  final List<StateOption> states;
  final List<String> topics;

  factory PreferenceOptions.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(dynamic v) =>
        (v as List? ?? const []).whereType<Map<String, dynamic>>().toList();
    return PreferenceOptions(
      langs: [
        for (final l in maps(json['langs']))
          LanguageOption(
            l['code'] as String,
            (l['name'] ?? l['code']) as String,
            (l['nativeName'] ?? l['name'] ?? l['code']) as String,
          ),
      ],
      states: [
        for (final s in maps(json['states']))
          StateOption(s['code'] as String, (s['name'] ?? s['code']) as String),
      ],
      topics: (json['topics'] as List? ?? const []).whereType<String>().toList(),
    );
  }
}

/// The user's feed preferences (`GET/PUT /preferences`).
class FeedPreferences {
  const FeedPreferences({
    this.langs = const [],
    this.state,
    this.topics = const [],
    this.onboarded = false,
  });

  final List<String> langs;
  final String? state;
  final List<String> topics;
  final bool onboarded;

  factory FeedPreferences.fromJson(Map<String, dynamic> json) => FeedPreferences(
    langs: (json['langs'] as List? ?? const []).whereType<String>().toList(),
    state: json['state'] as String?,
    topics: (json['topics'] as List? ?? const []).whereType<String>().toList(),
    onboarded: json['onboarded'] == true,
  );

  Map<String, dynamic> toUpdate() => {
    'langs': langs,
    'state': state,
    'topics': topics,
  };
}

class PreferencesException implements Exception {
  PreferencesException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PreferencesRepository {
  PreferencesRepository({ApiClient? client, TokenStore? tokens})
    : _client = client,
      _tokens = tokens;

  static final PreferencesRepository instance = PreferencesRepository();

  /// Set locally once the onboarding screen has been shown (saved or
  /// skipped), so we ask only once per install.
  static const String _promptedKey = 'feed_onboarding_prompted';

  final ApiClient? _client;
  final TokenStore? _tokens;
  ApiClient get _api => _client ?? ApiClient.instance;
  TokenStore get _store => _tokens ?? TokenStore.instance;

  PreferenceOptions? _options;

  Future<PreferenceOptions> options() async {
    if (_options != null) return _options!;
    final res = await _api.get('/preferences/options', auth: false);
    if (!res.ok || res.data is! Map || res.data['data'] is! Map) {
      throw PreferencesException(res.message ?? 'Could not load options (${res.statusCode})');
    }
    return _options = PreferenceOptions.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  Future<FeedPreferences> mine() async {
    final res = await _api.get('/preferences');
    if (!res.ok || res.data is! Map || res.data['data'] is! Map) {
      throw PreferencesException(res.message ?? 'Could not load preferences (${res.statusCode})');
    }
    return FeedPreferences.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  Future<FeedPreferences> save(FeedPreferences prefs) async {
    final res = await _api.put('/preferences', body: prefs.toUpdate());
    if (!res.ok || res.data is! Map || res.data['data'] is! Map) {
      throw PreferencesException(res.message ?? 'Could not save (${res.statusCode})');
    }
    await markPrompted();
    return FeedPreferences.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  Future<void> markPrompted() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_promptedKey, true);
  }

  /// True when a signed-in user has never set preferences and has not
  /// been asked on this device yet. Any failure means "don't ask".
  Future<bool> shouldOnboard() async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (sp.getBool(_promptedKey) == true) return false;
      await _store.load();
      if (!_store.hasSession) return false;
      final prefs = await mine();
      if (prefs.onboarded) {
        await markPrompted();
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
