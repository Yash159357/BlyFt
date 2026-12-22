import 'package:blyft/controller/services/preferences_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/news_category.dart';
import 'package:blyft/utils/logger.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    final p = AuthPalette.of(context);

    return Scaffold(
      backgroundColor: p.bgStart,
      body: OnboardingBackground(
        child: SafeArea(
          child: Column(
            children: [
              _topBar(l10n, p),
              Expanded(child: _body(l10n, p)),
              if (_options != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: CtaButton(
                    label:
                        (widget.onboarding ? l10n.continueLabel : l10n.save)
                            .toUpperCase(),
                    loading: _saving,
                    onPressed: _langs.isEmpty ? null : _save,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(AppLocalizations l10n, AuthPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (!widget.onboarding)
            IconButton(
              onPressed: () => context.pop(),
              icon: Icon(Icons.arrow_back_rounded, color: p.text),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            )
          else
            const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                widget.onboarding ? l10n.onboardingTitle : l10n.yourFeed,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: p.text,
                ),
              ),
            ),
          ),
          if (widget.onboarding)
            TextButton(
              onPressed: _saving ? null : _skip,
              child: Text(
                l10n.skip,
                style: TextStyle(
                  color: brandOf(context),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body(AppLocalizations l10n, AuthPalette p) {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: brandOf(context)));
    }
    final options = _options;
    if (options == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.preferencesLoadFailed,
                style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.mutedText, fontSize: 12),
                  ),
                ),
              TextButton(
                onPressed: _load,
                child: Text(l10n.retry, style: TextStyle(color: brandOf(context))),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      children: [
        if (widget.onboarding) ...[
          Text(
            l10n.onboardingIntro,
            style: TextStyle(fontSize: 15, height: 1.45, color: p.mutedText),
          ),
          const SizedBox(height: 24),
        ],
        _header(p, l10n.feedLanguages, l10n.feedLanguagesHint),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final lang in options.langs)
              ChoicePill(
                label:
                    lang.nativeName == lang.name
                        ? lang.name
                        : '${lang.nativeName} · ${lang.name}',
                selected: _langs.contains(lang.code),
                onTap: () {
                  final on = !_langs.contains(lang.code);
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
        const SizedBox(height: 28),
        _header(p, l10n.feedState, null),
        _StateField(
          label:
              options.states
                  .where((s) => s.code == _state)
                  .map((s) => s.name)
                  .firstOrNull,
          placeholder: l10n.feedStateNone,
          onTap: () => _pickState(options),
        ),
        const SizedBox(height: 28),
        _header(p, l10n.feedTopics, l10n.feedTopicsHint),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final topic in options.topics)
              ChoicePill(
                label: _topicLabel(l10n, topic),
                selected: _topics.contains(topic),
                onTap:
                    () => setState(
                      () =>
                          _topics.contains(topic)
                              ? _topics.remove(topic)
                              : _topics.add(topic),
                    ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickState(PreferenceOptions options) async {
    final picked = await showModalBottomSheet<_StateChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _StateSheet(states: options.states, selected: _state),
    );
    if (picked != null && mounted) setState(() => _state = picked.code);
  }

  Widget _header(AuthPalette p, String title, String? hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: p.text,
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(hint, style: TextStyle(fontSize: 13, color: p.mutedText)),
            ),
        ],
      ),
    );
  }
}

/// What the state sheet returns (null result = dismissed, no change).
class _StateChoice {
  const _StateChoice(this.code);
  final String? code;
}

/// Looks like the text fields on the sign-in screens; opens the state sheet.
class _StateField extends StatelessWidget {
  const _StateField({
    required this.label,
    required this.placeholder,
    required this.onTap,
  });

  final String? label;
  final String placeholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Semantics(
      button: true,
      label: label ?? placeholder,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: p.fieldFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: label == null ? p.fieldBorder : p.fieldBorderFilled,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.location_on_outlined, size: 20, color: p.iconIdle),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label ?? placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: label == null ? p.hint : p.text,
                  ),
                ),
              ),
              Icon(Icons.keyboard_arrow_down_rounded, color: p.iconIdle),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with a search box and the list of states.
class _StateSheet extends StatefulWidget {
  const _StateSheet({required this.states, required this.selected});

  final List<StateOption> states;
  final String? selected;

  @override
  State<_StateSheet> createState() => _StateSheetState();
}

class _StateSheetState extends State<_StateSheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final p = AuthPalette.of(context);
    final q = _query.trim().toLowerCase();
    final matches =
        widget.states.where((s) => s.name.toLowerCase().contains(q)).toList();
    final showNone = q.isEmpty;
    final height = MediaQuery.of(context).size.height * 0.78;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: p.panelTop,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: p.fieldBorder)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: p.track,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.feedState,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                style: TextStyle(color: p.text, fontSize: 15),
                cursorColor: brandOf(context),
                decoration: InputDecoration(
                  hintText: l10n.searchState,
                  hintStyle: TextStyle(color: p.hint),
                  prefixIcon: Icon(Icons.search_rounded, color: p.iconIdle),
                  suffixIcon:
                      _query.isEmpty
                          ? null
                          : IconButton(
                            icon: Icon(Icons.close_rounded, color: p.iconIdle),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                  filled: true,
                  fillColor: p.fieldFill,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: p.fieldBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: brandOf(context)),
                  ),
                ),
              ),
            ),
            Expanded(
              child:
                  matches.isEmpty
                      ? Center(
                        child: Text(
                          l10n.noMatchingState,
                          style: TextStyle(color: p.mutedText),
                        ),
                      )
                      : ListView(
                        padding: const EdgeInsets.only(bottom: 16),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        children: [
                          if (showNone)
                            _row(
                              p,
                              l10n.feedStateNone,
                              widget.selected == null,
                              () => Navigator.pop(
                                context,
                                const _StateChoice(null),
                              ),
                              muted: true,
                            ),
                          for (final s in matches)
                            _row(
                              p,
                              s.name,
                              s.code == widget.selected,
                              () => Navigator.pop(context, _StateChoice(s.code)),
                            ),
                        ],
                      ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    AuthPalette p,
    String label,
    bool selected,
    VoidCallback onTap, {
    bool muted = false,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: muted ? p.mutedText : p.text,
                ),
              ),
            ),
            if (selected) Icon(Icons.check_rounded, color: brandOf(context), size: 20),
          ],
        ),
      ),
    );
  }
}
