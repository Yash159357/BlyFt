import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_bloc.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_event.dart';
import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/common_widgets/particle_backdrop.dart';
import 'package:blyft/controller/services/news_services.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/views/common_widgets/list_of_article.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../l10n/app_localizations.dart';

class SearchResultsScreen extends StatefulWidget {
  final String query;

  const SearchResultsScreen({super.key, required this.query});

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen>
    with SingleTickerProviderStateMixin {
  late Future<List<Article>> _searchResults;
  late Animation<double> _animation;
  late AnimationController _animationController;
  final NewsService _newsService = NewsService();

  @override
  void initState() {
    super.initState();
    _searchResults = _newsService.searchNews(widget.query);

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _animationController.forward();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;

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
                        ScreenBackButton(
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            '${l10n.resultsFor} ${widget.query}',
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
                  Expanded(
                    child: FutureBuilder<List<Article>>(
                      future: _searchResults,
                      builder:
                          (context, snapshot) => _content(snapshot, p, l10n),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _launchArticle(String url) async {
    final currentTheme = context.read<ThemeCubit>().currentTheme;

    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: Text(
              '${AppLocalizations.of(context)!.failedToOpenArticle}: $e',
              style: TextStyle(color: Theme.of(context).colorScheme.onError),
            ),
            action: SnackBarAction(
              label: AppLocalizations.of(context)!.dismiss,
              textColor: currentTheme.primaryColor,
              onPressed: () {},
            ),
          ),
        );
      }
    }
  }

  Widget _content(
    AsyncSnapshot<List<Article>> snapshot,
    AuthPalette p,
    AppLocalizations l10n,
  ) {
    final brand = brandOf(context);

    if (snapshot.connectionState == ConnectionState.waiting) {
      return Center(
        child: CircularProgressIndicator(color: brand, strokeWidth: 3),
      );
    }

    if (snapshot.hasError) {
      return _message(
        p,
        icon: Icons.error_outline_rounded,
        iconColor: AuthPalette.error,
        title: '${l10n.error}: ${snapshot.error}',
        buttonLabel: l10n.retrySearch,
        onPressed:
            () => setState(() {
              _searchResults = _newsService.searchNews(widget.query);
            }),
      );
    }

    final results = snapshot.data ?? [];
    if (results.isEmpty) {
      return _message(
        p,
        icon: Icons.search_off_rounded,
        iconColor: brand,
        title: l10n.noResultsFoundFor(widget.query),
        subtitle: l10n.tryDifferentSearch,
        buttonLabel: l10n.searchAgain,
        onPressed: () => Navigator.of(context).pop(),
      );
    }

    return FadeTransition(
      opacity: _animation,
      child: ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: results.length,
        itemBuilder: (context, index) {
          final article = results[index];
          return ArticleListItem(
            onSide:
                () => context.read<BookmarkBloc>().add(
                  ToggleBookmarkEvent(article),
                ),
            article: article,
            onTap: () => _launchArticle(article.url),
            showBookmark: true,
            showRemove: false,
          );
        },
      ),
    );
  }

  Widget _message(
    AuthPalette p, {
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: iconColor.withAlpha(31),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: p.fieldBorder),
              ),
              child: Icon(icon, size: 40, color: iconColor),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: p.text,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.5, color: p.mutedText),
              ),
            ],
            const SizedBox(height: 28),
            CtaButton(label: buttonLabel, onPressed: onPressed),
          ],
        ),
      ),
    );
  }
}
