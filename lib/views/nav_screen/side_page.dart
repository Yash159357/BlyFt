import 'package:blyft/controller/services/news_services.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/models/news_category.dart';
import 'package:blyft/utils/logger.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/common_appbar.dart'
    show ParticlesPainter;
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/common_widgets/user_initials.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../controller/cubit/user_profile/user_profile_cubit.dart';
import '../../controller/cubit/user_profile/user_profile_state.dart';

/// The page on the left of the feed: profile, search, shortcuts, top news and
/// topics. One continuous surface in the same look as the sign-in screens.
class SidePage extends StatefulWidget {
  const SidePage({super.key});

  @override
  State<SidePage> createState() => _SidePageState();
}

class _SidePageState extends State<SidePage>
    with SingleTickerProviderStateMixin {
  final NewsService _newsService = NewsService();
  late Future<List<Article>> _topNewsFuture;
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _particles;

  @override
  void initState() {
    super.initState();
    _particles = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();
    Log.i('SIDE_PAGE: Screen started');
    _topNewsFuture = _newsService.fetchGeneralNews(page: 1, pageSize: 3);
    context.read<UserProfileCubit>().loadUserProfile();
  }

  @override
  void dispose() {
    _particles.dispose();
    _searchController.dispose();
    super.dispose();
  }

  bool _hasProfileImage(UserProfileState state, user) {
    return state.localProfileImage != null ||
        (user?.profileImageUrl != null && user!.profileImageUrl!.isNotEmpty);
  }

  ImageProvider? _getProfileImage(UserProfileState state, user) {
    if (state.localProfileImage != null) {
      return FileImage(state.localProfileImage!);
    }
    if (user?.profileImageUrl != null && user!.profileImageUrl!.isNotEmpty) {
      return NetworkImage(user.profileImageUrl!);
    }
    return null;
  }

  void _handleSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.pleaseEnterSearchQuery),
        ),
      );
      return;
    }
    Log.i('SIDE_PAGE: Navigating to SearchResults with query: $query');
    context.pushNamed('searchResults', queryParameters: {'query': query});
    _searchController.clear();
  }

  void _goHome(NewsCategory category) {
    context.goNamed(
      'home',
      pathParameters: {'category': category.index.toString()},
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -5) {
          Log.i('SIDE_PAGE: Navigating to Home via swipe gesture');
          _goHome(NewsCategory.forYou);
        }
      },
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: p.bgStart,
        body: OnboardingBackground(
          child: Stack(
            children: [
              _particleHeader(p),
              SafeArea(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    _header(p, l10n),
                    const SizedBox(height: 16),
                    _searchField(p, l10n),
                    const SizedBox(height: 22),
                    _shortcuts(p, l10n),
                    const SizedBox(height: 28),
                    _sectionLabel(p, l10n.topNews),
                    const SizedBox(height: 12),
                    _topNews(p, l10n),
                    const SizedBox(height: 28),
                    _sectionLabel(p, l10n.topics),
                    const SizedBox(height: 12),
                    _topics(l10n),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The drifting particles, kept from the old header, but faded out at the
  /// bottom so there is no hard edge between header and page.
  Widget _particleHeader(AuthPalette p) {
    final brand = brandOf(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 300,
      child: IgnorePointer(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback:
              (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.transparent],
                stops: [0.25, 1.0],
              ).createShader(rect),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      brand.withAlpha(p.isDark ? 70 : 28),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _particles,
                builder:
                    (_, __) => CustomPaint(
                      painter: ParticlesPainter(brand, _particles.value),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(AuthPalette p, AppLocalizations l10n) {
    final brand = brandOf(context);
    return Row(
      children: [
        BlocBuilder<UserProfileCubit, UserProfileState>(
          builder: (context, state) {
            final hasImage = _hasProfileImage(state, state.user);
            final name = state.user?.displayName;
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  Log.i('SIDE_PAGE: Navigating to Profile');
                  context.push('/sidepage/profile');
                },
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: p.fieldBorder, width: 1.5),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [p.tileStart, p.tileEnd],
                        ),
                        image:
                            hasImage
                                ? DecorationImage(
                                  image: _getProfileImage(state, state.user)!,
                                  fit: BoxFit.cover,
                                )
                                : null,
                      ),
                      alignment: Alignment.center,
                      child:
                          hasImage
                              ? null
                              : Text(
                                userInitials(name),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        (name ?? '').trim().isEmpty ? 'BlyFt' : name!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: l10n.myFeed,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticFeedback.selectionClick();
              Log.i('SIDE_PAGE: MY FEED button tapped - Navigating to Home');
              _goHome(NewsCategory.forYou);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.fieldFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.fieldBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.myFeed.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, size: 16, color: brand),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _searchField(AuthPalette p, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.fieldBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 20, color: p.iconIdle),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: p.text, fontSize: 15),
              cursorColor: brandOf(context),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.searchNewsTopics,
                hintStyle: TextStyle(color: p.hint, fontSize: 15),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onSubmitted: (_) {
                Log.i('SIDE_PAGE: Search submitted via keyboard');
                _handleSearch();
              },
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).searchFieldLabel,
            icon: Icon(Icons.arrow_forward_rounded, color: brandOf(context)),
            onPressed: _handleSearch,
          ),
        ],
      ),
    );
  }

  /// Shortcuts: a row of equal cards that scrolls if more are added.
  Widget _shortcuts(AuthPalette p, AppLocalizations l10n) {
    final items = <_Shortcut>[
      _Shortcut(
        l10n.myFeed,
        Icons.home_rounded,
        () => _goHome(NewsCategory.forYou),
      ),
      _Shortcut(
        l10n.topStories,
        Icons.trending_up_rounded,
        () => _goHome(NewsCategory.trending),
      ),
      _Shortcut(l10n.bookmarks, Icons.bookmark_rounded, () {
        Log.i('SIDE_PAGE: Navigating to Bookmarks');
        context.push('/sidepage/bookmark');
      }),
      _Shortcut(l10n.settings, Icons.settings_rounded, () {
        Log.i('SIDE_PAGE: Navigating to Settings');
        context.push('/sidepage/settings');
      }),
    ];
    final width = MediaQuery.of(context).size.width;
    // Four cards exactly fill the row; more would scroll.
    final cardWidth = ((width - 40 - 3 * 10) / 4).clamp(84.0, 120.0);
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) => _ShortcutCard(item: items[i], width: cardWidth),
      ),
    );
  }

  Widget _sectionLabel(AuthPalette p, String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: p.mutedText,
      ),
    );
  }

  Widget _topNews(AuthPalette p, AppLocalizations l10n) {
    return FutureBuilder<List<Article>>(
      future: _topNewsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Column(children: List.generate(3, (_) => _newsItem(p, null)));
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              l10n.failedToLoadTopNews,
              style: TextStyle(fontSize: 14, color: p.mutedText),
            ),
          );
        }
        return Column(
          children: [for (final a in snapshot.data!) _newsItem(p, a)],
        );
      },
    );
  }

  Widget _newsItem(AuthPalette p, Article? article) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: p.fieldBorder,
        borderRadius: BorderRadius.circular(4),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 80,
              height: 80,
              child:
                  article == null
                      ? Container(color: p.fieldFill)
                      : CachedNetworkImage(
                        imageUrl: article.urlToImage,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(color: p.fieldFill),
                        errorWidget:
                            (_, __, ___) => Container(
                              color: p.fieldFill,
                              child: Icon(
                                Icons.image_not_supported_outlined,
                                color: p.iconIdle,
                                size: 26,
                              ),
                            ),
                      ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                article == null
                    ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        bar(double.infinity, 14),
                        const SizedBox(height: 8),
                        bar(160, 14),
                        const SizedBox(height: 12),
                        bar(double.infinity, 10),
                      ],
                    )
                    : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          article.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          article.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: p.mutedText,
                          ),
                        ),
                      ],
                    ),
          ),
        ],
      ),
    );
  }

  Widget _topics(AppLocalizations l10n) {
    final topics = <(String, String, NewsCategory)>[
      (
        l10n.technology,
        'https://i.pinimg.com/736x/6b/8e/97/6b8e974572105a1e4096c1a8e2b6a7bc.jpg',
        NewsCategory.technology,
      ),
      (
        l10n.politics,
        'https://i.pinimg.com/736x/f2/c0/9c/f2c09c8daf5c64c92ea5738507f4ed26.jpg',
        NewsCategory.politics,
      ),
      (
        l10n.sports,
        'https://i.pinimg.com/736x/fe/67/49/fe674914b51da2170019d092e19f5440.jpg',
        NewsCategory.sports,
      ),
      (
        l10n.entertainment,
        'https://i.pinimg.com/736x/c1/f6/52/c1f6526d8499d10a45e27cee47281996.jpg',
        NewsCategory.entertainment,
      ),
      (
        l10n.health,
        'https://i.pinimg.com/736x/3d/42/04/3d42045f076135a461c62e1949a35099.jpg',
        NewsCategory.health,
      ),
      (
        l10n.business,
        'https://i.pinimg.com/736x/1c/4e/89/1c4e8918b36ea9a6e54eab713f630689.jpg',
        NewsCategory.business,
      ),
    ];
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.7,
      padding: EdgeInsets.zero,
      children: [
        for (final t in topics)
          _TopicCard(
            label: t.$1,
            imageUrl: t.$2,
            onTap: () {
              Log.i('SIDE_PAGE: Topic tapped: ${t.$1}');
              _goHome(t.$3);
            },
          ),
      ],
    );
  }
}

class _Shortcut {
  const _Shortcut(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({required this.item, required this.width});

  final _Shortcut item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Semantics(
      button: true,
      label: item.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.selectionClick();
          item.onTap();
        },
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: p.fieldFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.fieldBorder),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, size: 26, color: brandOf(context)),
              const SizedBox(height: 8),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({
    required this.label,
    required this.imageUrl,
    required this.onTap,
  });

  final String label;
  final String imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          decoration: BoxDecoration(
            color: p.fieldFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.fieldBorder),
            image: DecorationImage(
              image: CachedNetworkImageProvider(imageUrl),
              fit: BoxFit.cover,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x14000000), Color(0xCC000000)],
              ),
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
