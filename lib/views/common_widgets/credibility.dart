import 'package:blyft/controller/services/verification_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/app_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Colour for a credibility label. Muted on purpose: most news is "medium",
/// which must not look like a warning.
Color credibilityTone(String label, AuthPalette p) {
  switch (label) {
    case 'high':
      return AuthPalette.success;
    case 'low':
      return AuthPalette.warning;
    case 'false':
      return AuthPalette.error;
    case 'opinion':
      return p.mutedText;
    default:
      return p.accent;
  }
}

/// "82% credible" (or "Opinion") on a news card. Sits on the dark image
/// gradient, styled like the card's other chips. Tap opens [showHowWeChecked].
class CredibilityPill extends StatelessWidget {
  const CredibilityPill({super.key, required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final c = article.credibility;
    if (c == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final tone = credibilityTone(c.label, AuthPalette.dark);
    final text =
        c.isOpinion
            ? l10n.credibilityOpinion
            : c.label == 'false'
            ? l10n.credibilityRatedFalse
            : l10n.credibleScore('${c.score}');
    return Semantics(
      button: true,
      label: '$text. ${l10n.howWeChecked}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          showHowWeChecked(context, article);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(90),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withAlpha(60)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "How we checked" sheet: score, what it's based on, fact-check links.
Future<void> showHowWeChecked(BuildContext context, Article article) {
  return showAppSheet<void>(
    context: context,
    title: AppLocalizations.of(context)!.howWeChecked,
    options: [_HowWeChecked(article: article)],
  );
}

class _HowWeChecked extends StatefulWidget {
  const _HowWeChecked({required this.article});

  final Article article;

  @override
  State<_HowWeChecked> createState() => _HowWeCheckedState();
}

class _HowWeCheckedState extends State<_HowWeChecked> {
  late final Future<Verification?> _future;

  @override
  void initState() {
    super.initState();
    final id = widget.article.id;
    _future =
        id == null
            ? Future.value(null)
            : VerificationRepository().forArticle(id);
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    final c = widget.article.credibility;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.62,
      ),
      child: FutureBuilder<Verification?>(
        future: _future,
        builder: (context, snap) {
          final v = snap.data;
          final score = v?.score ?? c?.score;
          final label = v?.label ?? c?.label ?? 'medium';
          final level = v?.level ?? c?.level ?? 'basic';
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (score != null) _Header(score: score, label: label, level: level),
                const SizedBox(height: 18),
                if (snap.connectionState != ConnectionState.done)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.mutedText,
                        ),
                      ),
                    ),
                  )
                else if (snap.hasError)
                  _Muted(l10n.credibilityLoadFailed)
                else if (v != null) ...[
                  for (final r in v.reasons) _ReasonRow(reason: r),
                  if (v.factChecks.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      l10n.factChecksTitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.mutedText,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final f in v.factChecks) _FactCheckRow(factCheck: f),
                  ],
                ],
                const SizedBox(height: 16),
                Divider(height: 1, color: p.divider),
                const SizedBox(height: 12),
                _Muted(
                  label == 'opinion'
                      ? l10n.credibilityOpinionNote
                      : l10n.credibilityExplainer,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.score, required this.label, required this.level});

  final int score;
  final String label;
  final String level;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tone = credibilityTone(label, p);
    final opinion = label == 'opinion';
    final title = switch (label) {
      'high' => l10n.credibilityLabelHigh,
      'low' => l10n.credibilityLabelLow,
      'false' => l10n.credibilityLabelFalse,
      'opinion' => l10n.credibilityLabelOpinion,
      _ => l10n.credibilityLabelMedium,
    };
    final levelText = switch (level) {
      'full' => l10n.credibilityLevelFull,
      'factcheck' => l10n.credibilityLevelFactcheck,
      'human' => l10n.credibilityLevelHuman,
      _ => l10n.credibilityLevelBasic,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (!opinion) ...[
              Text(
                '$score%',
                style: TextStyle(
                  fontSize: 34,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: p.text,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: tone,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    levelText,
                    style: TextStyle(fontSize: 13, color: p.mutedText),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (!opinion) ...[
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 5,
              backgroundColor: p.track,
              valueColor: AlwaysStoppedAnimation(tone),
            ),
          ),
        ],
      ],
    );
  }
}

/// Localized wording for a reason code; the server's English text otherwise.
String reasonText(AppLocalizations l10n, VerificationReason r) {
  String p(String k) => r.params[k] ?? '';
  switch (r.code) {
    case 'source':
      return l10n.reasonSource(p('source'));
    case 'independent':
      return l10n.reasonIndependent(p('count'));
    case 'single':
      return l10n.reasonSingle;
    case 'wire':
      return l10n.reasonWire(p('agency'));
    case 'official':
      return l10n.reasonOfficial(p('source'));
    case 'disputed':
      // The note is English model output: show it only in English.
      return l10n.localeName == 'en' && p('note').isNotEmpty
          ? r.text
          : l10n.reasonDisputed;
    case 'updated':
      return l10n.reasonUpdated;
    case 'unconfirmed':
      return l10n.reasonUnconfirmed(p('hours'));
    case 'reports':
      return l10n.reasonReports;
    case 'pending':
      return l10n.reasonPending;
    case 'factcheck_false':
      return l10n.reasonFactcheckFalse(p('publisher'));
    case 'factcheck_misleading':
      return l10n.reasonFactcheckMisleading(p('publisher'));
    case 'factcheck_unproven':
      return l10n.reasonFactcheckUnproven(p('publisher'));
    case 'factcheck_true':
      return l10n.reasonFactcheckTrue(p('publisher'));
    case 'reports_factcheck':
      return l10n.reasonReportsFactcheck;
    case 'review_false':
      return l10n.reasonReviewFalse;
    case 'review_misleading':
      return l10n.reasonReviewMisleading;
    case 'review_unproven':
      return l10n.reasonReviewUnproven;
    case 'review_true':
      return l10n.reasonReviewTrue;
    case 'web_supported':
      return l10n.reasonWebSupported;
    case 'web_contradicted':
      return l10n.localeName == 'en' && p('note').isNotEmpty
          ? r.text
          : l10n.reasonWebContradicted;
    default:
      return r.text;
  }
}

IconData _reasonIcon(String code) {
  if (code.startsWith('factcheck_') || code.startsWith('review_')) {
    return Icons.fact_check_outlined;
  }
  switch (code) {
    case 'source':
      return Icons.newspaper_outlined;
    case 'independent':
      return Icons.groups_outlined;
    case 'single':
    case 'pending':
      return Icons.person_outline;
    case 'wire':
      return Icons.copy_all_outlined;
    case 'official':
      return Icons.account_balance_outlined;
    case 'disputed':
    case 'web_contradicted':
      return Icons.compare_arrows_rounded;
    case 'updated':
      return Icons.update_rounded;
    case 'unconfirmed':
      return Icons.hourglass_empty_rounded;
    case 'reports':
      return Icons.flag_outlined;
    case 'web_supported':
      return Icons.travel_explore_rounded;
    default:
      return Icons.info_outline_rounded;
  }
}

Future<void> _open(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.reason});

  final VerificationReason reason;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    final url = reason.url;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_reasonIcon(reason.code), size: 18, color: p.mutedText),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              reasonText(l10n, reason),
              style: TextStyle(fontSize: 14, height: 1.35, color: p.text),
            ),
          ),
          if (url != null) ...[
            const SizedBox(width: 8),
            Icon(Icons.open_in_new_rounded, size: 16, color: p.accent),
          ],
        ],
      ),
    );
    if (url == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _open(url),
      child: row,
    );
  }
}

class _FactCheckRow extends StatelessWidget {
  const _FactCheckRow({required this.factCheck});

  final VerificationFactCheck factCheck;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final f = factCheck;
    final tone = switch (f.verdict) {
      'false' => AuthPalette.error,
      'misleading' => AuthPalette.warning,
      'true' => AuthPalette.success,
      _ => p.mutedText,
    };
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _open(f.url),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.fieldFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.fieldBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          f.publisher,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                      ),
                      if ((f.rating ?? '').isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tone.withAlpha(36),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            f.rating!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: tone,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (f.claim.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      f.claim,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: p.mutedText,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.open_in_new_rounded, size: 16, color: p.accent),
          ],
        ),
      ),
    );
  }
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        height: 1.45,
        color: AuthPalette.of(context).mutedText,
      ),
    );
  }
}
