import 'dart:async';
import 'package:blyft/utils/logger.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:blyft/controller/services/bookmark_services.dart';
import 'package:blyft/models/article_model.dart';
import 'bookmark_event.dart';
import 'bookmark_state.dart';

class BookmarkBloc extends Bloc<BookmarkEvent, BookmarkState> {
  final BookmarkServices repository;

  BookmarkBloc(this.repository) : super(BookmarkInitial()) {
    on<ToggleBookmarkEvent>(_onToggleBookmark);
    on<LoadBookmarksEvent>(_onLoadBookmarks);
  }

  /// Optimistic toggle: the UI updates immediately, the backend sync runs
  /// afterwards and is rolled back if it fails.
  Future<void> _onToggleBookmark(
    ToggleBookmarkEvent event,
    Emitter<BookmarkState> emit,
  ) async {
    _log("on<ToggleBookmarkEvent started with: ${event.article}");
    final article = event.article;

    // Normally we already hold the list; if not, read it from local storage
    // (a fast disk read) so we know whether this is an add or a remove.
    final current =
        state is BookmarksLoaded
            ? (state as BookmarksLoaded).bookmarks
            : await repository.getBookmarksFromLocal();

    emit(BookmarksLoaded(_toggled(current, article)));

    try {
      await repository.toggleBookmark(article);
    } catch (e, stackTrace) {
      _log("Error in ToggleBookmarkEvent, rolling back: $e");
      addError(e, stackTrace);
      // Undo only this article so other toggles made meanwhile are kept.
      final latest =
          state is BookmarksLoaded
              ? (state as BookmarksLoaded).bookmarks
              : current;
      emit(BookmarksLoaded(_toggled(latest, article)));
    }
  }

  List<Article> _toggled(List<Article> bookmarks, Article article) {
    final exists = bookmarks.any((a) => a.url == article.url);
    return exists
        ? bookmarks.where((a) => a.url != article.url).toList()
        : [...bookmarks, article];
  }

  Future<void> _onLoadBookmarks(
    LoadBookmarksEvent event,
    Emitter<BookmarkState> emit,
  ) async {
    _log("on<LoadBookmarksEvent> started");
    try {
      final bookmarks = await repository.getBookmarks();
      emit(BookmarksLoaded(bookmarks));
    } catch (e, stackTrace) {
      _log("Error in LoadBookmarksEvent: $e");
      addError(e, stackTrace);
      emit(BookmarkError('Failed to load bookmarks: $e'));
    }
  }

  @override
  void onTransition(Transition<BookmarkEvent, BookmarkState> transition) {
    super.onTransition(transition);
    _log("Transition: ${transition.event}-> ${transition.nextState}");
  }

  @override
  void onError(Object error, StackTrace stackTrace) {
    super.onError(error, stackTrace);
    _log("onError: $error\n$stackTrace");
  }

  void _log(String message) {
    // Centralized logging format
    Log.d("BOOKMARK_BLOC:$message");
  }
}

