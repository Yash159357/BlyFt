import 'package:blyft/utils/logger.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_event.dart';
import 'package:blyft/views/common_widgets/list_of_article.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_bloc.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_state.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/common_widgets/particle_backdrop.dart';
import 'package:blyft/l10n/app_localizations.dart';

class BookmarkScreen extends StatefulWidget {
  const BookmarkScreen({super.key});

  @override
  State<BookmarkScreen> createState() => _BookmarkScreenState();
}

class _BookmarkScreenState extends State<BookmarkScreen>
    with SingleTickerProviderStateMixin {
  late Animation<double> _animation;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    Log.i('BOOKMARK_SCREEN: Screen started');
    Log.i('BOOKMARK_SCREEN: Loading bookmarks');
    context.read<BookmarkBloc>().add(LoadBookmarksEvent());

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

  Future<void> _launchUrl(String url) async {
    Log.i('BOOKMARK_SCREEN: Opening article URL: $url');
    if (!await launchUrl(Uri.parse(url))) {
      Log.e('BOOKMARK_SCREEN: Could not launch URL: $url');
      throw Exception('Could not launch $url');
    } else {
      Log.i('BOOKMARK_SCREEN: Successfully launched URL');
    }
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
                          onTap: () {
                            Log.i('BOOKMARK_SCREEN: Navigating back');
                            Navigator.of(context).pop();
                          },
                        ),
                        const SizedBox(width: 14),
                        Text(
                          l10n.bookmarks,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: p.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: FadeTransition(
                      opacity: _animation,
                      child: BlocBuilder<BookmarkBloc, BookmarkState>(
                        builder: (context, state) {
                          if (state is BookmarksLoaded) {
                            return state.bookmarks.isEmpty
                                ? _buildEmptyState(p, l10n)
                                : _buildBookmarksList(state.bookmarks);
                          }
                          return Center(
                            child: CircularProgressIndicator(
                              color: brandOf(context),
                              strokeWidth: 3,
                            ),
                          );
                        },
                      ),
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

  Widget _buildEmptyState(AuthPalette p, AppLocalizations l10n) {
    final brand = brandOf(context);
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
                color: brand.withAlpha(31),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: p.fieldBorder),
              ),
              child: Icon(
                Icons.bookmark_border_rounded,
                size: 40,
                color: brand,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              l10n.noBookmarksYet,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: p.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.articlesSavedWillAppearHere,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.5, color: p.mutedText),
            ),
            const SizedBox(height: 28),
            CtaButton(
              label: l10n.discoverNews,
              onPressed: () {
                Log.i('BOOKMARK_SCREEN: Discover News tapped - going back');
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookmarksList(List<Article> bookmarks) {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: bookmarks.length,
      itemBuilder: (context, index) {
        final article = bookmarks[index];
        return Padding(
          padding: EdgeInsets.zero,
          child: ArticleListItem(
            showRemove: true,
            article: article,
            onSide: () {
              Log.i('BOOKMARK_SCREEN: Removing bookmark: ${article.title}');
              context.read<BookmarkBloc>().add(ToggleBookmarkEvent(article));
            },
            onTap: () {
              Log.i('BOOKMARK_SCREEN: Article tapped: ${article.title}');
              _launchUrl(article.url);
            },
          ),
        );
      },
    );
  }
}
