import 'package:blyft/models/article_model.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_bloc.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_state.dart';

/// A saved or searched article: thumbnail, source, title and one action.
/// Flat panel in the same palette as the sign-in screens.
class ArticleListItem extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;
  final VoidCallback onSide;
  final bool showBookmark;
  final bool showRemove;

  const ArticleListItem({
    super.key,
    required this.article,
    required this.onSide,
    required this.onTap,
    this.showRemove = false,
    this.showBookmark = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final brand = brandOf(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            height: 112,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.fieldBorder),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 92,
                    height: 92,
                    child: CachedNetworkImage(
                      imageUrl: article.urlToImage,
                      fit: BoxFit.cover,
                      placeholder:
                          (_, __) => Container(
                            color: p.track,
                            child: Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: p.mutedText,
                                ),
                              ),
                            ),
                          ),
                      errorWidget:
                          (_, __, ___) => Container(
                            color: p.track,
                            child: Icon(
                              Icons.image_not_supported_outlined,
                              color: p.iconIdle,
                              size: 28,
                            ),
                          ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              article.sourceName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: brand,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('MMM d').format(article.publishedAt),
                            style: TextStyle(color: p.mutedText, fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Text(
                          article.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            color: p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (showBookmark || showRemove) ...[
                  const SizedBox(width: 6),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child:
                        showBookmark
                            ? _bookmarkButton(context, p, brand)
                            : _iconAction(
                              p,
                              icon: Icons.close_rounded,
                              color: AuthPalette.error,
                              tooltip: 'Remove',
                            ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bookmarkButton(BuildContext context, AuthPalette p, Color brand) {
    return BlocBuilder<BookmarkBloc, BookmarkState>(
      builder: (context, state) {
        final saved =
            state is BookmarksLoaded &&
            state.bookmarks.any((a) => a.url == article.url);
        return _iconAction(
          p,
          icon: saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
          color: saved ? brand : p.iconIdle,
          tooltip: 'Bookmark',
        );
      },
    );
  }

  Widget _iconAction(
    AuthPalette p, {
    required IconData icon,
    required Color color,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          onSide();
        },
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withAlpha(28),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 19, color: color),
        ),
      ),
    );
  }
}
