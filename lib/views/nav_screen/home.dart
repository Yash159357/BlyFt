import 'dart:async';

import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_bloc.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_event.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_state.dart';
import 'package:blyft/controller/bloc/news_scroll_bloc/news_scroll_bloc.dart';
import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/models/news_category.dart';
import 'package:blyft/utils/deep_links.dart';
import 'package:blyft/utils/logger.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:blyft/controller/services/reaction_service.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:blyft/controller/services/tutorial_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:blyft/l10n/app_localizations.dart';
import '../common_widgets/end_of_news.dart';
import '../common_widgets/app_sheet.dart';
import '../common_widgets/credibility.dart';
import 'package:blyft/controller/services/report_repository.dart';
import '../common_widgets/feed_tour.dart';
import '../../controller/services/backend_service.dart';
import 'package:blyft/controller/services/event_tracker.dart';
import 'package:blyft/controller/services/preferences_repository.dart';
import 'package:blyft/controller/services/push_service.dart';

class HomeScreen extends StatelessWidget {
  final NewsCategory category;

  const HomeScreen({super.key, this.category = NewsCategory.general});

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: _HomeScreenContent(category: category));
  }
}

class _HomeScreenContent extends StatefulWidget {
  final NewsCategory category;
  const _HomeScreenContent({this.category = NewsCategory.general});

  @override
  State<_HomeScreenContent> createState() => _HomeScreenContentState();
}

class _HomeScreenContentState extends State<_HomeScreenContent> {
  late PageController _pageController;

  // What the first-run tour points at, on the card the feed opens on.
  final GlobalKey _credibilityKey = GlobalKey();
  final GlobalKey _headlineKey = GlobalKey();
  final GlobalKey _chatbotKey = GlobalKey();
  int _tourIndex = 0;
  bool _tourPending = false;

  // Reading signals: how long each card stayed on screen.
  List<Article> _articles = const [];
  int _shownIndex = 0;
  DateTime _shownAt = DateTime.now();

  void _recordDwell() {
    if (_shownIndex < _articles.length) {
      EventTracker.instance.trackView(
        _articles[_shownIndex],
        DateTime.now().difference(_shownAt),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    Log.i("HOME: HomeScreen started");
    final newsBloc = context.read<NewsBloc>();
    final currentState = newsBloc.state;

    int initialPage = 0;
    if (currentState is NewsLoaded &&
        currentState.category == widget.category) {
      initialPage = currentState.currentIndex;
    } else {
      newsBloc.add(FetchInitialNews(category: widget.category));
    }

    _pageController = PageController(initialPage: initialPage);
    _shownIndex = initialPage;
    _tourIndex = initialPage;
    _shownAt = DateTime.now();

    // Check if tutorial should be shown
    _checkTutorial();
  }

  Future<void> _checkTutorial() async {
    // Wait for the UI to build
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _maybeOnboard();
      if (!mounted) return;
      PushService.instance.flushPending();
      // Ask for notification permission once the user is in (not on first launch).
      unawaited(
        PushService.instance.registerIfSignedIn(
          lang: Localizations.localeOf(context).languageCode,
        ),
      );
      if (!await TutorialService.shouldShowHomeScreenTutorial()) return;
      _tourPending = true;
      if (await _waitForFirstCard()) await _showTutorial();
      _tourPending = false;
    });
  }

  /// Waits until a story card is on screen and nothing covers the feed.
  /// No time limit: on a slow network the first load can take a while.
  /// False only if the feed was closed first (the tour then runs next launch).
  Future<bool> _waitForFirstCard() async {
    while (true) {
      if (!mounted) return false;
      final onTop = ModalRoute.of(context)?.isCurrent ?? true;
      if (onTop && _chatbotKey.currentContext != null) {
        // Let the image and entrance animations finish first.
        await Future.delayed(const Duration(milliseconds: 600));
        if (!mounted) return false;
        // Still in view after the pause? (The user may have scrolled away.)
        if (_chatbotKey.currentContext != null &&
            (ModalRoute.of(context)?.isCurrent ?? true)) {
          return true;
        }
      }
      await Future.delayed(const Duration(milliseconds: 300));
    }
  }

  /// First visit to For You by a user with no feed preferences: ask for
  /// languages, state and topics once, then reload the feed.
  Future<void> _maybeOnboard() async {
    if (widget.category != NewsCategory.forYou) return;
    if (!await PreferencesRepository.instance.shouldOnboard()) return;
    if (!mounted) return;
    final saved = await context.push<bool>('/preferences?onboarding=1');
    if (saved == true && mounted) {
      context.read<NewsBloc>().add(FetchInitialNews(category: widget.category));
    }
  }

  Future<void> _showTutorial() async {
    final l10n = AppLocalizations.of(context)!;
    await showFeedTour(
      context,
      labels: FeedTourLabels(
        next: l10n.next,
        skip: l10n.tourSkip,
        done: l10n.tourDone,
      ),
      steps: [
        FeedTourStep(
          icon: Icons.swipe_up_rounded,
          title: l10n.tourSwipeUpTitle,
          body: l10n.tourSwipeUpBody,
          gesture: TourGesture.swipeUp,
        ),
        FeedTourStep(
          icon: Icons.swipe_right_rounded,
          title: l10n.tourSwipeRightTitle,
          body: l10n.tourSwipeRightBody,
          gesture: TourGesture.swipeRight,
        ),
        FeedTourStep(
          target: _credibilityKey,
          icon: Icons.verified_outlined,
          title: l10n.tourCredibilityTitle,
          body: l10n.tourCredibilityBody,
        ),
        FeedTourStep(
          target: _headlineKey,
          icon: Icons.bookmark_border_rounded,
          title: l10n.tourSaveTitle,
          body: l10n.tourSaveBody,
        ),
        FeedTourStep(
          target: _chatbotKey,
          icon: Icons.chat_bubble_outline_rounded,
          title: l10n.tourChatTitle,
          body: l10n.tourChatBody,
        ),
      ],
    );
    await TutorialService.completeHomeScreenTutorial();
  }

  @override
  void dispose() {
    _recordDwell();
    _pageController.dispose();
    super.dispose();
  }

  String _getCategoryName(NewsCategory category) {
    final l10n = AppLocalizations.of(context)!;
    switch (category) {
      case NewsCategory.general:
        return l10n.general;
      case NewsCategory.business:
        return l10n.business;
      case NewsCategory.entertainment:
        return l10n.entertainment;
      case NewsCategory.health:
        return l10n.health;
      case NewsCategory.sports:
        return l10n.sports;
      case NewsCategory.technology:
        return l10n.technology;
      case NewsCategory.politics:
        return l10n.politics;
      case NewsCategory.forYou:
        return l10n.myFeed;
      case NewsCategory.trending:
        return l10n.topStories;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 24, 24, 24),
      body: BlocConsumer<NewsBloc, NewsState>(
        listener: (context, state) {},
        builder: (context, state) {
          if (state is NewsLoading) {
            return _buildLoadingShimmer();
          } else if (state is NewsLoaded) {
            if (state.category != widget.category) {
              return _buildLoadingShimmer();
            }
            return _buildNewsViewPager(context, state);
          } else if (state is NewsError) {
            return Center(
              child: Text(
                state.message,
                style: const TextStyle(color: Colors.red, fontSize: 18),
              ),
            );
          }
          return const Center(child: CircularProgressIndicator());
        },
      ),
    );
  }

  Widget _buildNewsViewPager(BuildContext context, NewsLoaded state) {
    final articles = state.articles;
    _articles = articles;
    if (articles.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context)!.noArticlesFound,
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    final visibleIndex = state.currentIndex.clamp(0, articles.length - 1);
    final reason = articles[visibleIndex].reason;

    return Stack(
      children: [
        GestureDetector(
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity;
            if (velocity != null && velocity > 300) {
              Log.i("HOME: Navigating to SidePage via swipe");
              context.goNamed('sidepage');
            }
          },
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                itemCount:
                    state.hasReachedMax
                        ? articles.length + 1
                        : articles.length + 1,
                onPageChanged: (index) {
                  Log.i("HOME: User scrolled to page $index");
                  _recordDwell();
                  _shownIndex = index;
                  _shownAt = DateTime.now();
                  // Before the tour has run, keep its targets on the card in view.
                  if (_tourPending && _tourIndex != index) {
                    setState(() => _tourIndex = index);
                  }
                  context.read<NewsBloc>().add(UpdateNewsIndex(index));

                  if (!state.hasReachedMax && index >= articles.length - 3) {
                    context.read<NewsBloc>().add(
                      FetchNextPage(index, widget.category),
                    );
                  }
                },
                itemBuilder: (context, index) {
                  if (index >= articles.length) {
                    return EndOfNewsScreen();
                  }
                  final article = articles[index];
                  return _NewsCard(
                    article: article,
                    credibilityKey:
                        index == _tourIndex ? _credibilityKey : null,
                    headlineKey: index == _tourIndex ? _headlineKey : null,
                    chatbotKey: index == _tourIndex ? _chatbotKey : null,
                  );
                },
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        Text(
                          _getCategoryName(widget.category),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontFamily: 'Poppins',
                            shadows: [
                              Shadow(
                                blurRadius: 15.0,
                                color: Color.fromRGBO(0, 0, 0, 0.5),
                                offset: Offset(2.0, 2.0),
                              ),
                            ],
                          ),
                        ),
                        // Why-am-I-seeing-this label for the card on screen.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: 12,
                                right: 4,
                              ),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child:
                                    reason == null
                                        ? const SizedBox.shrink()
                                        : _ReasonChip(
                                          key: ValueKey(reason.text),
                                          reason: reason,
                                        ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingShimmer() {
    return Shimmer.fromColors(
      baseColor: const Color.fromARGB(255, 19, 19, 19),
      highlightColor: const Color.fromARGB(255, 11, 11, 11),
      child: Container(
        height: MediaQuery.of(context).size.height,
        width: MediaQuery.of(context).size.width,
        color: const Color.fromARGB(255, 27, 27, 27),
      ),
    );
  }
}

/// "Why am I seeing this?" label from the For You / Trending feeds.
class _ReasonChip extends StatelessWidget {
  const _ReasonChip({super.key, required this.reason});

  final ArticleReason reason;

  IconData get _icon {
    switch (reason.type) {
      case 'trending':
        return Icons.local_fire_department_outlined;
      case 'similar':
        return Icons.favorite_border;
      case 'local':
        return Icons.place_outlined;
      case 'explore':
        return Icons.explore_outlined;
      case 'entity':
        return Icons.person_outline;
      case 'topic':
        return Icons.tag;
      case 'source':
        return Icons.newspaper_outlined;
      case 'latest':
        return Icons.schedule;
      default:
        return Icons.auto_awesome_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(90),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(60)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 14, color: Colors.white),
          const Gap(6),
          Flexible(
            child: Text(
              reason.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatefulWidget {
  final Article article;
  final GlobalKey? credibilityKey;
  final GlobalKey? headlineKey;
  final GlobalKey? chatbotKey;

  const _NewsCard({
    required this.article,
    this.credibilityKey,
    this.headlineKey,
    this.chatbotKey,
  });

  @override
  State<_NewsCard> createState() => _NewsCardState();
}

class _NewsCardState extends State<_NewsCard> {
  late FlutterTts flutterTts;
  bool isPlaying = false;
  bool isLoading = false;
  bool isLiked = false;
  bool isDisliked = false;

  @override
  void initState() {
    super.initState();
    initTts();
    ReactionQueue()
        .preloadReactions()
        .then((_) {
          try {
            final liked = ReactionQueue().isArticleLiked(widget.article.url);
            final disliked = ReactionQueue().isArticleDisliked(
              widget.article.url,
            );
            if (mounted) {
              setState(() {
                isLiked = liked;
                isDisliked = disliked;
              });
            }
          } catch (_) {
            // ignore
          }
        })
        .catchError((_) {
          // ignore preload errors
        });
  }

  initTts() {
    flutterTts = FlutterTts();
    flutterTts.setCompletionHandler(() {
      setState(() {
        isPlaying = false;
      });
    });
  }

  @override
  void dispose() {
    flutterTts.stop();
    super.dispose();
  }

  Future<void> _speak() async {
    if (isPlaying) {
      await flutterTts.stop();
      setState(() {
        isPlaying = false;
      });
    } else {
      setState(() {
        isLoading = true;
      });

      String textToSpeak =
          "${widget.article.title}. ${widget.article.description}";

      await flutterTts.setLanguage("en-US");
      await flutterTts.setSpeechRate(0.5);
      await flutterTts.setVolume(1.0);
      await flutterTts.setPitch(1.0);

      setState(() {
        isLoading = false;
        isPlaying = true;
      });

      await flutterTts.speak(textToSpeak);
    }
  }

  void _handleLike() {
    // Optimistic UI update
    final previousLiked = isLiked;
    final previousDisliked = isDisliked;

    setState(() {
      if (isLiked) {
        isLiked = false;
      } else {
        isLiked = true;
        isDisliked = false;
      }
    });

    // Enqueue background API call. Errors are swallowed inside the queue.
    if (isLiked && !previousLiked) {
      ReactionQueue().enqueueLike(widget.article);
      // If we had previously disliked and now switched to like, enqueue removal of dislike
      if (previousDisliked) {
        ReactionQueue().enqueueRemoveDislike(widget.article);
      }
    } else if (!isLiked && previousLiked) {
      ReactionQueue().enqueueRemoveLike(widget.article);
    }

    Log.d('Article ${isLiked ? 'liked' : 'unliked'}: ${widget.article.title}');
  }

  void _handleDislike() {
    // Optimistic UI update
    final previousDisliked = isDisliked;
    final previousLiked = isLiked;

    setState(() {
      if (isDisliked) {
        isDisliked = false;
      } else {
        isDisliked = true;
        isLiked = false;
      }
    });

    if (isDisliked && !previousDisliked) {
      ReactionQueue().enqueueDislike(widget.article);
      if (previousLiked) {
        ReactionQueue().enqueueRemoveLike(widget.article);
      }
    } else if (!isDisliked && previousDisliked) {
      ReactionQueue().enqueueRemoveDislike(widget.article);
    }

    Log.d(
      'Article ${isDisliked ? 'disliked' : 'undisliked'}: ${widget.article.title}',
    );
  }

  Future<void> _handleShare() async {
    EventTracker.instance.trackShare(widget.article);
    try {
      // Prepare article data for the API
      final articleData = {
        'title': widget.article.title,
        'description': widget.article.description,
        'url': widget.article.url,
        'urlToImage': widget.article.urlToImage,
        'publishedAt': widget.article.publishedAt.toIso8601String(),
        'sourceName': widget.article.sourceName,
        'author': widget.article.author,
        'content': widget.article.content,
      };

      // Call the share API
      final response = await ApiService().shareArticle(articleData);

      if (response.success && response.data != null) {
        final shareId = response.data['newsId'];
        final fromServer = response.data['shareUrl'];
        final shareUrl =
            fromServer is String && fromServer.startsWith('http')
                ? fromServer
                : shareUrlForArticle('$shareId');
        Log.d('Share URL: $shareUrl');

        await Share.share(
          'Check out this article: ${widget.article.title}\n\n$shareUrl',
          subject: widget.article.title,
        );
        Log.d('Article shared successfully with id: $shareId');
      } else {
        // Fallback: share the original URL
        await Share.share(
          'Check out this article: ${widget.article.title}\n\n${widget.article.url}',
          subject: widget.article.title,
        );
        Log.w('API share failed, shared original URL: ${response.message}');
      }
    } catch (e) {
      // On error, share the original URL
      await Share.share(
        'Check out this article: ${widget.article.title}\n\n${widget.article.url}',
        subject: widget.article.title,
      );
      Log.e('Share error, shared original URL', e);
    }
  }

  void _showLessLikeThis() {
    final l10n = AppLocalizations.of(context)!;
    final article = widget.article;
    final messenger = ScaffoldMessenger.of(context);
    void done(void Function(Article) send) {
      send(article);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.feedbackThanks)));
    }

    showAppSheet<void>(
      context: context,
      title: l10n.lessLikeThis,
      options: [
        SheetOption(
          icon: Icons.block_rounded,
          label: l10n.hideStoriesFrom(article.sourceName),
          onTap: () => done(EventTracker.instance.hideSource),
        ),
        if (article.category != null)
          SheetOption(
            icon: Icons.thumb_down_alt_outlined,
            label: l10n.notInterestedIn(article.category!),
            onTap: () => done(EventTracker.instance.notInterested),
          ),
        if (article.id != null)
          SheetOption(
            icon: Icons.flag_outlined,
            label: l10n.reportStory,
            onTap: () {
              Navigator.of(context).pop();
              _showReport();
            },
          ),
      ],
    );
  }

  /// Report as fake / misleading / old (`POST /verify/reports`). Reports put
  /// the story in front of the BlyFt review team.
  void _showReport() {
    final l10n = AppLocalizations.of(context)!;
    final id = widget.article.id;
    if (id == null) return;
    final messenger = ScaffoldMessenger.of(context);
    Future<void> send(ReportReason reason) async {
      Navigator.of(context).pop();
      final result = await ReportRepository().report(id, reason);
      final text = switch (result) {
        ReportResult.sent => l10n.reportThanks,
        ReportResult.alreadyReported => l10n.reportAlready,
        ReportResult.tooMany => l10n.reportTooMany,
        ReportResult.failed => l10n.reportFailed,
      };
      messenger.showSnackBar(SnackBar(content: Text(text)));
    }

    showAppSheet<void>(
      context: context,
      title: l10n.reportWhatsWrong,
      options: [
        SheetOption(
          icon: Icons.report_outlined,
          label: l10n.reportFake,
          onTap: () => send(ReportReason.fake),
        ),
        SheetOption(
          icon: Icons.rule_rounded,
          label: l10n.reportMisleading,
          onTap: () => send(ReportReason.misleading),
        ),
        SheetOption(
          icon: Icons.history_rounded,
          label: l10n.reportOld,
          onTap: () => send(ReportReason.old),
        ),
        SheetOption(
          icon: Icons.more_horiz_rounded,
          label: l10n.reportOther,
          onTap: () => send(ReportReason.other),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentTheme = context.read<ThemeCubit>().currentTheme;

    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        image: DecorationImage(
          image: CachedNetworkImageProvider(widget.article.urlToImage),
          fit: BoxFit.cover,
          onError: (exception, stackTrace) {},
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Color.fromARGB(230, 4, 4, 4),
                  Colors.transparent,
                  Color.fromARGB(230, 4, 4, 4),
                ],
                stops: [0.1, 0.7, 1.0],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: currentTheme.primaryColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        widget.article.sourceName.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    if (widget.article.credibility != null) ...[
                      const Gap(8),
                      KeyedSubtree(
                        key: widget.credibilityKey,
                        child: CredibilityPill(article: widget.article),
                      ),
                    ],
                    const Gap(12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          DateFormat(
                            'MMM dd, y • h:mm a',
                          ).format(widget.article.publishedAt),
                          style: TextStyle(
                            color: Colors.white.withAlpha(229),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(20),
                // Bookmark Issue
                _TappableHeadline(
                  title: widget.article.title,
                  article: widget.article,
                  headlineKey: widget.headlineKey,
                ),
                const Gap(16),
                Text(
                  widget.article.description,
                  style: TextStyle(
                    color: Colors.white.withAlpha(229),
                    fontSize: 16,
                    height: 1.4,
                  ),
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                ),
                const Gap(12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (widget.article.author.trim().isEmpty) {
                      return Row(
                        children: [
                          GestureDetector(
                            onTap: _speak,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(26),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withAlpha(51),
                                  width: 1,
                                ),
                              ),
                              child:
                                  isLoading
                                      ? SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white.withAlpha(204),
                                        ),
                                      )
                                      : Icon(
                                        isPlaying
                                            ? Icons.stop
                                            : Icons.volume_up_rounded,
                                        color: Colors.white.withAlpha(204),
                                        size: 16,
                                      ),
                            ),
                          ),
                        ],
                      );
                    }

                    // Calculate if author text would take more than 80% of available width
                    final authorText = 'By ${widget.article.author}';
                    final textPainter = TextPainter(
                      text: TextSpan(
                        text: authorText,
                        style: TextStyle(
                          color: Colors.white.withAlpha((0.6 * 255).toInt()),
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      textDirection: Directionality.of(context),
                    )..layout();

                    final authorTextWidth = textPainter.width;
                    final shouldWrap =
                        authorTextWidth > (constraints.maxWidth * 0.8);

                    if (shouldWrap) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            authorText,
                            style: TextStyle(
                              color: Colors.white.withAlpha(
                                (0.6 * 255).toInt(),
                              ),
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const Gap(8),
                          GestureDetector(
                            onTap: _speak,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(26),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withAlpha(51),
                                  width: 1,
                                ),
                              ),
                              child:
                                  isLoading
                                      ? SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white.withAlpha(204),
                                        ),
                                      )
                                      : Icon(
                                        isPlaying
                                            ? Icons.stop
                                            : Icons.volume_up_rounded,
                                        color: Colors.white.withAlpha(204),
                                        size: 16,
                                      ),
                            ),
                          ),
                        ],
                      );
                    } else {
                      return Row(
                        children: [
                          Text(
                            authorText,
                            style: TextStyle(
                              color: Colors.white.withAlpha(
                                (0.6 * 255).toInt(),
                              ),
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const Gap(8),
                          GestureDetector(
                              onTap: _speak,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(26),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withAlpha(51),
                                  width: 1,
                                ),
                              ),
                              child:
                                  isLoading
                                      ? SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white.withAlpha(204),
                                        ),
                                      )
                                      : Icon(
                                        isPlaying
                                            ? Icons.stop
                                            : Icons.volume_up_rounded,
                                        color: Colors.white.withAlpha(204),
                                        size: 16,
                                      ),
                            ),
                          ),
                        ],
                      );
                    }
                  },
                ),
                const Gap(24),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Like/Dislike Buttons
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: _handleLike,
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color:
                                            isLiked
                                                ? currentTheme.primaryColor
                                                    .withAlpha(51)
                                                : Colors.transparent,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color:
                                              isLiked
                                                  ? currentTheme.primaryColor
                                                  : Colors.white.withAlpha(51),
                                          width: 1,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.thumb_up_outlined,
                                        color:
                                            isLiked
                                                ? currentTheme.primaryColor
                                                : Colors.white.withAlpha(204),
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                  const Gap(12),
                                  GestureDetector(
                                    onTap: _handleDislike,
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color:
                                            isDisliked
                                                ? currentTheme.primaryColor
                                                    .withAlpha(51)
                                                : Colors.transparent,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color:
                                              isDisliked
                                                  ? currentTheme.primaryColor
                                                  : Colors.white.withAlpha(51),
                                          width: 1,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.thumb_down_outlined,
                                        color:
                                            isDisliked
                                                ? currentTheme.primaryColor
                                                : Colors.white.withAlpha(204),
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(10),
                              IconButton(
                                icon: const Icon(
                                  Icons.open_in_new_rounded,
                                  color: Colors.white,
                                  size: 23,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 8,
                                ),
                                constraints: const BoxConstraints(),
                                style: const ButtonStyle(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () {
                                  Log.i(
                                    'HOME.DART: Opening article URL: ${widget.article.url}',
                                  );
                                  EventTracker.instance.trackReadFull(
                                    widget.article,
                                  );
                                  _launchUrl(widget.article.url);
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.share_rounded,
                                  color: Colors.white,
                                  size: 23,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 8,
                                ),
                                constraints: const BoxConstraints(),
                                style: const ButtonStyle(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _handleShare,
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.info_outline,
                                  color: Colors.white,
                                  size: 23,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 8,
                                ),
                                constraints: const BoxConstraints(),
                                style: const ButtonStyle(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () {
                                  Log.i(
                                    'HOME.DART: Navigating to Contact Us page',
                                  );
                                  context.pushNamed("contactUs");
                                },
                              ),
                              IconButton(
                                tooltip:
                                    AppLocalizations.of(context)!.lessLikeThis,
                                icon: const Icon(
                                  Icons.more_horiz_rounded,
                                  color: Colors.white,
                                  size: 23,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 8,
                                ),
                                constraints: const BoxConstraints(),
                                style: const ButtonStyle(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _showLessLikeThis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    IconButton(
                      key: widget.chatbotKey,
                      onPressed: () {
                        Log.i(
                          'HOME: Navigating to Chatbot for article: ${widget.article.title}',
                        );
                        context.pushNamed('chat', extra: widget.article);
                      },
                      icon: Image.asset(
                        'assets/logos/chatbot.gif',
                        width: 40,
                        height: 40,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TappableHeadline extends StatefulWidget {
  final String title;
  final Article article;
  final GlobalKey? headlineKey;
  const _TappableHeadline({
    required this.title,
    required this.article,
    this.headlineKey,
  });

  @override
  State<_TappableHeadline> createState() => _TappableHeadlineState();
}

class _TappableHeadlineState extends State<_TappableHeadline> {
  bool _isToggling = false;

  void _handleToggleBookmark() async {
    if (_isToggling) return; // Prevent multiple taps

    setState(() {
      _isToggling = true;
    });

    context.read<BookmarkBloc>().add(ToggleBookmarkEvent(widget.article));

    // Reset the toggling state after a delay
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      setState(() {
        _isToggling = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentTheme = context.read<ThemeCubit>().currentTheme;
    return BlocBuilder<BookmarkBloc, BookmarkState>(
      builder: (context, state) {
        final isBookmarked =
            state is BookmarksLoaded
                ? state.bookmarks.any((a) => a.url == widget.article.url)
                : false;
        return GestureDetector(
          key: widget.headlineKey,
          onTap: _isToggling ? null : _handleToggleBookmark,
          child: Text(
            widget.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isBookmarked ? currentTheme.primaryColor : Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }
}

Future<void> _launchUrl(String url) async {
  if (!await launchUrl(Uri.parse(url))) {
    Log.e('HOME.DART: Could not launch URL: $url');
    throw Exception('Could not launch $url');
  } else {
    Log.i('HOME.DART: Successfully launched URL: $url');
  }
}
