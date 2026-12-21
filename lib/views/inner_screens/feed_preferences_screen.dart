import 'package:blyft/controller/services/preferences_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/news_category.dart';
import 'package:blyft/utils/logger.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Languages, state and topics that seed the For You feed.
///
/// [onboarding] = shown once after login: has a Skip action and goes to
/// For You when done. Otherwise (from Settings) it pops with `true` on save.
class FeedPreferencesScreen extends StatefulWidget {
  const FeedPreferencesScreen({
    super.key,
    this.onboarding = false,
    this.repository,
  });

  final bool onboarding;
  final PreferencesRepository? repository;

  @override
  State<FeedPreferencesScreen> createState() => _FeedPreferencesScreenState();
}

class _FeedPreferencesScreenState extends State<FeedPreferencesScreen> {
  static const int maxLangs = 6;

  PreferencesRepository get _repo =>
      widget.repository ?? PreferencesRepository.instance;

  PreferenceOptions? _options;
  final Set<String> _langs = {};
  String? _state;
  final Set<String> _topics = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([_repo.options(), _repo.mine()]);
      final options = results[0] as PreferenceOptions;
      final mine = results[1] as FeedPreferences;
      if (!mounted) return;
      setState(() {
        _options = options;
        _langs
          ..clear()
          ..addAll(mine.langs.where((c) => options.langs.any((l) => l.code == c)));
        if (_langs.isEmpty) _langs.addAll(_defaultLangs(options));
        _state = options.states.any((s) => s.code == mine.state) ? mine.state : null;
        _topics
          ..clear()
          ..addAll(mine.topics.where(options.topics.contains));
        _loading = false;
      });
    } catch (e) {
      Log.w('<FEED_PREFS> load failed: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  /// English plus the app language, when we have sources in it.
  Iterable<String> _defaultLangs(PreferenceOptions options) {
    final appLang = Localizations.localeOf(context).languageCode;
    return {'en', appLang}.where((c) => options.langs.any((l) => l.code == c));
  }

  Future<void> _save() async {
    if (_langs.isEmpty) return;
    setState(() => _saving = true);
    try {
      await _repo.save(
        FeedPreferences(
          langs: _langs.toList(),
          state: _state,
          topics: _topics.toList(),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.preferencesSaved)),
      );
      _finish(saved: true);
    } catch (e) {
      Log.w('<FEED_PREFS> save failed: $e');
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _skip() async {
    await _repo.markPrompted();
    if (mounted) _finish(saved: false);
  }

  void _finish({required bool saved}) {
    if (context.canPop()) {
      context.pop(saved);
    } else {
      context.go('/home/${NewsCategory.forYou.index}');
    }
  }

  String _topicLabel(AppLocalizations l10n, String topic) {
    switch (topic) {
      case 'politics':
        return l10n.politics;
      case 'business':
        return l10n.business;
      case 'technology':
        return l10n.technology;
      case 'sports':
        return l10n.sports;
      case 'entertainment':
        return l10n.entertainment;
      case 'health':
        return l10n.health;
      case 'world':
        return l10n.topicWorld;
      case 'science':
        return l10n.topicScience;
      case 'education':
        return l10n.topicEducation;
      case 'environment':
        return l10n.topicEnvironment;
      case 'crime':
        return l10n.topicCrime;
      case 'lifestyle':
        return l10n.topicLifestyle;
      default:
        return topic.isEmpty ? topic : topic[0].toUpperCase() + topic.substring(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.onboarding ? l10n.onboardingTitle : l10n.yourFeed),
        automaticallyImplyLeading: !widget.onboarding,
        actions: [
          if (widget.onboarding)
            TextButton(onPressed: _saving ? null : _skip, child: Text(l10n.skip)),
        ],
      ),
      body: SafeArea(child: _body(l10n, theme)),
      bottomNavigationBar:
          _options == null
              ? null
              : SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: FilledButton(
                  onPressed: _saving || _langs.isEmpty ? null : _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child:
                      _saving
                          ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Text(widget.onboarding ? l10n.continueLabel : l10n.save),
                ),
              ),
    );
  }

  Widget _body(AppLocalizations l10n, ThemeData theme) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final options = _options;
    if (options == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.preferencesLoadFailed),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(_error!, style: theme.textTheme.bodySmall),
              ),
            TextButton(onPressed: _load, child: Text(l10n.retry)),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.onboarding) ...[
          Text(l10n.onboardingIntro, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 20),
        ],
        _header(theme, l10n.feedLanguages, l10n.feedLanguagesHint),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final lang in options.langs)
              FilterChip(
                label: Text(
                  lang.nativeName == lang.name
                      ? lang.name
                      : '${lang.nativeName} · ${lang.name}',
                ),
                selected: _langs.contains(lang.code),
                onSelected: (on) {
                  setState(() {
                    if (on && _langs.length < maxLangs) {
                      _langs.add(lang.code);
                    } else if (!on && _langs.length > 1) {
                      _langs.remove(lang.code);
                    }
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 24),
        _header(theme, l10n.feedState, null),
        DropdownButtonFormField<String?>(
          initialValue: _state,
          isExpanded: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text(l10n.feedStateNone)),
            for (final s in options.states)
              DropdownMenuItem<String?>(value: s.code, child: Text(s.name)),
          ],
          onChanged: (v) => setState(() => _state = v),
        ),
        const SizedBox(height: 24),
        _header(theme, l10n.feedTopics, l10n.feedTopicsHint),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final topic in options.topics)
              FilterChip(
                label: Text(_topicLabel(l10n, topic)),
                selected: _topics.contains(topic),
                onSelected:
                    (on) => setState(
                      () => on ? _topics.add(topic) : _topics.remove(topic),
                    ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _header(ThemeData theme, String title, String? hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          if (hint != null)
            Text(hint, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
