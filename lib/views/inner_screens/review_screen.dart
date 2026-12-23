import 'package:blyft/controller/services/review_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/common_widgets/particle_backdrop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Team only (Settings → Team → Review queue, shown to reviewer accounts):
/// stories readers reported or outlets dispute, most urgent first.
class ReviewQueueScreen extends StatefulWidget {
  const ReviewQueueScreen({super.key, this.repository});

  final ReviewRepository? repository;

  @override
  State<ReviewQueueScreen> createState() => _ReviewQueueScreenState();
}

class _ReviewQueueScreenState extends State<ReviewQueueScreen> {
  late final ReviewRepository _repo = widget.repository ?? ReviewRepository();
  List<ReviewItem>? _items;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items == null;
      _error = null;
    });
    try {
      final items = await _repo.queue();
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(ReviewItem item) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewStoryScreen(id: item.id, repository: _repo),
      ),
    );
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final p = AuthPalette.of(context);
    return _ScreenFrame(
      title: l10n.reviewQueue,
      child: Builder(
        builder: (context) {
          if (_loading) return const _Loading();
          final items = _items;
          if (items == null) {
            return _ErrorRetry(message: _error ?? '', onRetry: _load);
          }
          return RefreshIndicator(
            onRefresh: _load,
            child:
                items.isEmpty
                    ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 120),
                        Center(
                          child: Text(
                            l10n.reviewEmpty,
                            style: TextStyle(color: p.mutedText, fontSize: 15),
                          ),
                        ),
                      ],
                    )
                    : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder:
                          (_, i) => _QueueCard(
                            item: items[i],
                            onTap: () => _open(items[i]),
                          ),
                    ),
          );
        },
      ),
    );
  }
}

String _whyText(AppLocalizations l10n, String why, ReviewItem item) =>
    switch (why) {
      'reported' => l10n.reviewWhyReported('${item.reports}'),
      'disputed' => l10n.reviewWhyDisputed,
      'unconfirmed' => l10n.reviewWhyUnconfirmed,
      'factchecked' => l10n.reviewWhyFactchecked,
      'wide_low' => l10n.reviewWhyWideLow,
      _ => why,
    };

Color _labelTone(String? label, AuthPalette p) => switch (label) {
  'high' => AuthPalette.success,
  'low' => AuthPalette.warning,
  'false' => AuthPalette.error,
  'medium' => p.accent,
  _ => p.mutedText,
};

class _QueueCard extends StatelessWidget {
  const _QueueCard({required this.item, required this.onTap});

  final ReviewItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: p.fieldFill,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.fieldBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: p.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _ScoreBadge(score: item.score, label: item.label),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final w in item.why)
                    _Chip(
                      text: _whyText(l10n, w, item),
                      tone:
                          w == 'reported' || w == 'disputed'
                              ? AuthPalette.warning
                              : null,
                    ),
                  _Chip(text: l10n.reviewOutlets(item.sourceCount)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score, required this.label});

  final int? score;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final tone = _labelTone(label, p);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withAlpha(32),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        score == null ? '–' : '$score%',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: tone,
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.tone});

  final String text;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final c = tone ?? p.mutedText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone == null ? Colors.transparent : c.withAlpha(28),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: tone == null ? p.fieldBorderFilled : Colors.transparent,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c),
      ),
    );
  }
}

/// The evidence for one story and the verdict form.
class ReviewStoryScreen extends StatefulWidget {
  const ReviewStoryScreen({super.key, required this.id, this.repository});

  final String id;
  final ReviewRepository? repository;

  @override
  State<ReviewStoryScreen> createState() => _ReviewStoryScreenState();
}

class _ReviewStoryScreenState extends State<ReviewStoryScreen> {
  late final ReviewRepository _repo = widget.repository ?? ReviewRepository();
  final _note = TextEditingController();
  final _link = TextEditingController();
  ReviewStory? _story;
  String? _error;
  String? _verdict;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await _repo.story(widget.id);
      if (mounted) setState(() => _story = s);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save({bool clear = false}) async {
    final l10n = AppLocalizations.of(context)!;
    if (!clear && _verdict == null) return;
    if (!clear && _verdict != 'true' && _note.text.trim().isEmpty) {
      _snack(l10n.reviewNoteRequired);
      return;
    }
    setState(() => _saving = true);
    try {
      final score = await _repo.setVerdict(
        widget.id,
        verdict: _verdict,
        note: _note.text,
        url: _link.text,
        clear: clear,
      );
      if (!mounted) return;
      _snack(l10n.reviewSaved(score == null ? '–' : '$score'));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        _snack(l10n.reviewSaveFailed(e is StateError ? e.message : '$e'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final s = _story;
    return _ScreenFrame(
      title: l10n.reviewVerdict,
      child:
          s == null
              ? (_error == null
                  ? const _Loading()
                  : _ErrorRetry(message: _error!, onRetry: _load))
              : _content(context, l10n, s),
    );
  }

  String _verdictName(AppLocalizations l10n, String v) => switch (v) {
    'true' => l10n.verdictTrue,
    'misleading' => l10n.verdictMisleading,
    'false' => l10n.verdictFalse,
    _ => l10n.verdictUnproven,
  };

  String _reasonName(AppLocalizations l10n, String r) => switch (r) {
    'fake' => l10n.reviewReasonFake,
    'misleading' => l10n.reviewReasonMisleading,
    'old' => l10n.reviewReasonOld,
    _ => l10n.reviewReasonOther,
  };

  Widget _content(BuildContext context, AppLocalizations l10n, ReviewStory s) {
    final p = AuthPalette.of(context);
    final muted = TextStyle(fontSize: 13, height: 1.4, color: p.mutedText);
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
      children: [
        Text(
          s.title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            height: 1.3,
            color: p.text,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _ScoreBadge(score: s.score, label: s.label),
            if (s.stakes == 'high')
              _Chip(text: l10n.reviewHighStakes, tone: AuthPalette.warning),
            if (s.kind == 'opinion' || s.kind == 'analysis')
              _Chip(text: l10n.reviewOpinion),
            if (s.verdict != null)
              _Chip(
                text: l10n.reviewCurrent(_verdictName(l10n, s.verdict!)),
                tone: p.accent,
              ),
          ],
        ),
        if (s.claims.isNotEmpty) ...[
          _Section(l10n.reviewClaims),
          for (final c in s.claims)
            _Panel(
              children: [
                Text(
                  c.text,
                  style: TextStyle(fontSize: 14, height: 1.4, color: p.text),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.reviewBacked('${c.supports}', '${c.contradicts}'),
                  style: muted,
                ),
                if (c.note != null) ...[
                  const SizedBox(height: 4),
                  Text(c.note!, style: muted),
                ],
                if (c.updated) ...[
                  const SizedBox(height: 4),
                  Text(l10n.reviewLaterUpdate, style: muted),
                ],
              ],
            ),
        ],
        if (s.factChecks.isNotEmpty) ...[
          _Section(l10n.reviewFactChecks),
          for (final f in s.factChecks)
            _Panel(
              onTap: () => _launch(f.url),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${f.publisher} · ${f.rating ?? f.verdict}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                    ),
                    Text(f.relation, style: muted),
                  ],
                ),
                const SizedBox(height: 4),
                Text(f.claim, style: muted),
              ],
            ),
        ],
        _Section(l10n.reviewCoverage),
        for (final a in s.articles)
          _Panel(
            onTap: () => _launch(a.url),
            children: [
              Text(
                a.source,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.mutedText,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                a.title,
                style: TextStyle(fontSize: 14, height: 1.35, color: p.text),
              ),
            ],
          ),
        if (s.reportCount > 0) ...[
          _Section('${l10n.reviewReaderReports} · ${s.reportCount}'),
          if (s.brigading)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l10n.reviewBrigading,
                style: muted.copyWith(color: AuthPalette.warning),
              ),
            ),
          for (final r in s.reports)
            _Panel(
              onTap:
                  r.evidenceUrl == null ? null : () => _launch(r.evidenceUrl!),
              children: [
                Text(
                  [
                    _reasonName(l10n, r.reason),
                    if (r.newAccount) l10n.reviewNewAccount,
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.text,
                  ),
                ),
                if (r.note != null) ...[
                  const SizedBox(height: 4),
                  Text(r.note!, style: muted),
                ],
                if (r.evidenceUrl != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    r.evidenceUrl!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted.copyWith(color: p.accent),
                  ),
                ],
              ],
            ),
        ],
        _Section(l10n.reviewVerdict),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in const ['true', 'misleading', 'false', 'unproven'])
              ChoiceChip(
                label: Text(_verdictName(l10n, v)),
                selected: _verdict == v,
                onSelected: (_) => setState(() => _verdict = v),
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _verdict == v ? Colors.white : p.text,
                ),
                selectedColor: p.ctaStart,
                backgroundColor: p.fieldFill,
                side: BorderSide(
                  color: _verdict == v ? p.ctaStart : p.fieldBorder,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _Field(controller: _note, hint: l10n.reviewNoteHint, maxLines: 3),
        const SizedBox(height: 10),
        _Field(
          controller: _link,
          hint: l10n.reviewLinkHint,
          keyboard: TextInputType.url,
        ),
        const SizedBox(height: 16),
        CtaButton(
          label: l10n.reviewSave,
          loading: _saving,
          onPressed: _verdict == null ? null : () => _save(),
        ),
        if (s.verdict != null) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _saving ? null : () => _save(clear: true),
              child: Text(
                l10n.reviewClear,
                style: TextStyle(
                  color: AuthPalette.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _launch(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 0, 8),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: AuthPalette.of(context).mutedText,
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children, this.onTap});

  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.fieldBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.maxLines = 1,
    this.keyboard,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final TextInputType? keyboard;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c),
    );
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboard,
      style: TextStyle(color: p.text, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: p.hint),
        filled: true,
        fillColor: p.fieldFill,
        contentPadding: const EdgeInsets.all(14),
        enabledBorder: border(p.fieldBorder),
        focusedBorder: border(p.fieldBorderFilled),
      ),
    );
  }
}

class _ScreenFrame extends StatelessWidget {
  const _ScreenFrame({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Scaffold(
      backgroundColor: p.bgStart,
      body: OnboardingBackground(
        child: Stack(
          children: [
            const ParticleBackdrop(height: 240),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: Row(
                      children: [
                        ScreenBackButton(onTap: () => Navigator.pop(context)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: p.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator(color: brandOf(context), strokeWidth: 3),
  );
}

class _ErrorRetry extends StatelessWidget {
  const _ErrorRetry({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.mutedText),
            ),
            const SizedBox(height: 16),
            CtaButton(
              label: AppLocalizations.of(context)!.retry,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
