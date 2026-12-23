import 'package:blyft/views/inner_screens/feed_preferences_screen.dart';
import 'package:blyft/views/inner_screens/notification_settings_screen.dart';
import 'package:blyft/views/inner_screens/review_screen.dart';
import 'package:blyft/controller/services/event_tracker.dart';
import 'package:blyft/controller/services/push_service.dart';
import 'package:blyft/views/inner_screens/about_screen.dart';
import 'package:blyft/views/inner_screens/contact_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/controller/services/theme_service.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/models/news_category.dart';
import 'package:blyft/views/auth/auth.dart';
import 'package:blyft/views/auth/email_verification.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:blyft/firebase_options.dart';
import 'package:blyft/views/inner_screens/chat_screen.dart';
import 'package:blyft/views/inner_screens/profile.dart';
import 'package:blyft/views/inner_screens/search_result.dart';
import 'package:blyft/views/inner_screens/settings.dart';
import 'package:blyft/views/intro_screen/intro_screen.dart';
import 'package:blyft/views/inner_screens/bookmark.dart';
import 'package:blyft/views/nav_screen/home.dart';
import 'package:blyft/views/nav_screen/side_page.dart';
import 'package:blyft/views/splash_screen.dart';
import 'package:blyft/controller/services/bookmark_services.dart';
import 'package:blyft/controller/services/news_services.dart';
import 'package:blyft/controller/bloc/bookmark_bloc/bookmark_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:blyft/controller/cubit/user_profile/user_profile_cubit.dart';
import 'package:blyft/controller/services/auth_service.dart';
import 'package:blyft/controller/services/backend_service.dart' as backend;
import 'package:blyft/controller/bloc/news_scroll_bloc/news_scroll_bloc.dart';
import 'package:blyft/controller/cubit/theme/theme_state.dart';
import 'package:blyft/models/theme_model.dart';
import 'package:blyft/views/inner_screens/shared_news_screen.dart';
// ADD THESE IMPORTS
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:blyft/controller/services/notification_service.dart';
import 'package:app_links/app_links.dart';
// LOGGER IMPORT
import 'package:blyft/utils/deep_links.dart';
import 'package:blyft/utils/logger.dart';
// LOCALIZATION IMPORTS
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/controller/cubit/locale/locale_cubit.dart';
import 'package:blyft/controller/cubit/locale/locale_state.dart';

// Create a router with auth state handling
final _routes = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      name: 'splash',
      builder: (context, state) {
        Log.d("[Main][RouteBuilder]: Building splash screen");
        return const SplashScreen();
      },
    ),
    GoRoute(
      path: '/auth',
      name: 'auth',
      builder: (context, state) {
        Log.d("[Main][RouteBuilder]: Building auth screen");
        return const AuthScreen();
      },
    ),
    GoRoute(
      path: '/email-verification',
      name: 'email-verification',
      builder: (context, state) {
        final email = state.uri.queryParameters['email'] ?? '';
        final isFromLogin = state.uri.queryParameters['isFromLogin'] == 'true';
        Log.d(
          "[Main][RouteBuilder]: Building email verification screen for email: $email",
        );
        return EmailVerificationScreen(email: email, isFromLogin: isFromLogin);
      },
    ),
    GoRoute(
      path: '/preferences',
      name: 'preferences',
      builder: (context, state) {
        final onboarding = state.uri.queryParameters['onboarding'] == '1';
        return FeedPreferencesScreen(onboarding: onboarding);
      },
    ),
    GoRoute(
      path: '/review',
      name: 'review',
      builder: (context, state) => const ReviewQueueScreen(),
    ),
    GoRoute(
      path: '/notification-settings',
      name: 'notificationSettings',
      builder: (context, state) => const NotificationSettingsScreen(),
    ),
    GoRoute(
      path: '/contactUs',
      name: 'contactUs',
      builder: (context, state) {
        Log.d("[Main][RouteBuilder]: Building contact us screen");
        return const ContactUsScreen();
      },
    ),
    GoRoute(
      path: '/aboutUs',
      name: 'aboutUs',
      builder: (context, state) {
        Log.d("[Main][RouteBuilder]: Building about us screen");
        return const AboutUsScreen();
      },
    ),
    GoRoute(
      path: '/intro',
      name: 'intro',
      builder: (context, state) {
        Log.d("[Main][RouteBuilder]: Building introduction screen");
        return const IntroductionScreen();
      },
    ),
    GoRoute(
      path: '/sidepage',
      name: 'sidepage',
      pageBuilder: (context, state) {
        Log.d("[Main][RouteBuilder]: Building side page with slide transition");
        return CustomTransitionPage(
          key: state.pageKey,
          child: const SidePage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(-1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            return SlideTransition(
              position: Tween(
                begin: begin,
                end: end,
              ).chain(CurveTween(curve: curve)).animate(animation),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 225),
        );
      },
      routes: [
        GoRoute(
          path: '/bookmark',
          name: 'bookmark',
          pageBuilder: (context, state) {
            Log.d(
              "[Main][RouteBuilder]: Building bookmark screen with scale/fade transition",
            );
            return CustomTransitionPage(
              key: state.pageKey,
              child: const BookmarkScreen(),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) {
                // Combine scale and fade animations
                return Align(
                  alignment: Alignment.center,
                  child: FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: animation.drive(
                        Tween<double>(
                          begin: 0.0,
                          end: 1.0,
                        ).chain(CurveTween(curve: Curves.easeInOutQuad)),
                      ),
                      child: child,
                    ),
                  ),
                );
              },
              transitionDuration: const Duration(milliseconds: 225),
            );
          },
        ),
        GoRoute(
          path: 'settings', // CORRECTED: Removed leading '/'
          name: 'settings',
          pageBuilder: (context, state) {
            Log.d(
              "[Main][RouteBuilder]: Building settings screen with scale/fade transition",
            );
            return CustomTransitionPage(
              key: state.pageKey,
              child: const SettingsScreen(),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) {
                return Align(
                  alignment: Alignment.center,
                  child: FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: animation.drive(
                        Tween<double>(
                          begin: 0.0,
                          end: 1.0,
                        ).chain(CurveTween(curve: Curves.easeInOutQuad)),
                      ),
                      child: child,
                    ),
                  ),
                );
              },
              transitionDuration: const Duration(milliseconds: 225),
            );
          },
        ),
        GoRoute(
          path: 'profile', // CORRECTED: Removed leading '/'
          name: 'profile',
          pageBuilder: (context, state) {
            Log.d(
              "[Main][RouteBuilder]: Building profile screen with scale/fade transition",
            );
            return CustomTransitionPage(
              key: state.pageKey,
              child: const ProfileScreen(),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) {
                return Align(
                  alignment: Alignment.center,
                  child: FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: animation.drive(
                        Tween<double>(
                          begin: 0.0,
                          end: 1.0,
                        ).chain(CurveTween(curve: Curves.easeInOutQuad)),
                      ),
                      child: child,
                    ),
                  ),
                );
              },
              transitionDuration: const Duration(milliseconds: 225),
            );
          },
        ),
        GoRoute(
          path: 'searchResults', // CORRECTED: Removed leading '/'
          name: 'searchResults',
          pageBuilder: (context, state) {
            final query = state.uri.queryParameters['query'] ?? '';
            Log.d(
              "[Main][RouteBuilder]: Building search results screen for query: $query",
            );
            return CustomTransitionPage(
              key: state.pageKey,
              child: SearchResultsScreen(
                query:
                    state.uri.queryParameters['query']!, // Only query parameter
              ),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) {
                // Combine scale and fade animations
                return Align(
                  alignment: Alignment.center,
                  child: FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: animation.drive(
                        Tween<double>(
                          begin: 0.0,
                          end: 1.0,
                        ).chain(CurveTween(curve: Curves.easeInOutQuad)),
                      ),
                      child: child,
                    ),
                  ),
                );
              },
              transitionDuration: const Duration(milliseconds: 225),
            );
          },
        ),
      ],
    ),
    GoRoute(
      path: '/home/:category',
      name: 'home',
      pageBuilder: (context, state) {
        final categoryIndex = int.parse(
          state.pathParameters['category'] ?? '0',
        );
        final category = NewsCategory.fromIndex(categoryIndex);
        Log.d(
          "[Main][RouteBuilder]: Building home screen for category: ${category.name} (index: $categoryIndex)",
        );
        return CustomTransitionPage(
          key: state.pageKey,
          child: HomeScreen(category: category),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.easeInOut;
            return SlideTransition(
              position: Tween(
                begin: begin,
                end: end,
              ).chain(CurveTween(curve: curve)).animate(animation),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 225),
        );
      },
    ),
    GoRoute(
      path: '/chat',
      name: 'chat',
      pageBuilder: (context, state) {
        final article = state.extra as Article?;
        Log.d(
          "[Main][RouteBuilder]: Building chat screen for article: ${article?.title ?? 'unknown'}",
        );
        return CustomTransitionPage(
          key: state.pageKey,
          child: ChatScreen(article: article!),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            // Combine scale and fade animations
            return Align(
              alignment: Alignment.center,
              child: FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: animation.drive(
                    Tween<double>(
                      begin: 0.0,
                      end: 1.0,
                    ).chain(CurveTween(curve: Curves.easeInOutQuad)),
                  ),
                  child: child,
                ),
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 225),
        );
      },
    ),
    // https://<backend>/n/<id> share links: Flutter's own deep-link handling
    // hands the path to the router, so map it onto the shared-article screen.
    GoRoute(
      path: '/n/:id',
      redirect:
          (context, state) =>
              '/share?id=${Uri.encodeQueryComponent(state.pathParameters['id']!)}',
    ),
    GoRoute(
      path: '/share',
      name: 'share',
      builder: (context, state) {
        final id = state.uri.queryParameters['id'];
        Log.d("[Main][RouteBuilder]: Building shared news screen for id: $id");
        return SharedNewsScreen(newsId: id!);
      },
    ),
  ],
  // Add redirect logic to handle authentication state
  redirect: (context, state) {
    Log.d(
      "[Main][Router]: Handling redirect for route: ${state.matchedLocation}",
    );

    // Allow access to splash screen
    if (state.matchedLocation == '/splash') {
      Log.d("[Main][Router]: Allowing access to splash screen");
      return null;
    }

    // Check for routes that should be accessible without authentication
    final allowedPaths = ['/auth', '/intro', '/email-verification'];
    if (allowedPaths.contains(state.matchedLocation)) {
      Log.d(
        "[Main][Router]: Allowing access to unauthenticated route: ${state.matchedLocation}",
      );
      return null;
    }

    // Get the AuthService instance
    final authService = AuthService();

    // If user is not signed in, redirect to auth
    if (!authService.isAuthenticated) {
      Log.w("[Main][Router]: User not authenticated, redirecting to /auth");
      return '/auth';
    }

    // If user is authenticated but email is not verified, redirect to email verification
    if (authService.isAuthenticated && !authService.isEmailVerified) {
      final currentUser = authService.currentUser;
      if (currentUser != null) {
        Log.w(
          "[Main][Router]: User authenticated but email not verified, redirecting to email verification",
        );
        return '/email-verification?email=${Uri.encodeComponent(currentUser.email)}&isFromLogin=true';
      }
    }

    // Allow access to authenticated routes
    Log.d(
      "[Main][Router]: User authenticated and verified, allowing access to: ${state.matchedLocation}",
    );
    return null;
  },
);

void main() async {
  try {
    Log.i("[Main][main]: App initialization started");

    Log.d("[Main][main]: Ensuring widgets binding initialization");
    WidgetsFlutterBinding.ensureInitialized();
    Log.d("[Main][main]: Widgets binding initialization completed");

    Log.d("[Main][main]: Initializing Firebase");
    // Guard against duplicate init on hot restart (native plugin may init first).
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    Log.i("[Main][main]: Firebase initialization completed");

    Log.d("[Main][main]: Setting system UI mode to immersive sticky");
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    Log.d("[Main][main]: System UI mode set successfully");

    Log.d("[Main][main]: Initializing timezone data");
    tz.initializeTimeZones();
    Log.d("[Main][main]: Timezone data initialization completed");

    Log.d("[Main][main]: Initializing AuthService");
    await AuthService().initializeAuth();
    Log.i("[Main][main]: AuthService initialization completed");

    Log.d("[Main][main]: Initializing ApiService");
    await backend.ApiService().initializeTokens();
    Log.i("[Main][main]: ApiService initialization completed");

    // Reading signals for the personalised feed (batched, flushed on pause).
    EventTracker.instance.start();

    // Push notifications: taps open the article (or For You).
    PushService.instance.onOpen = (target) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (target.route == 'article' && target.articleId != null) {
          _routes.push('/share?id=${target.articleId}');
        } else {
          _routes.go('/home/${NewsCategory.forYou.index}');
        }
      });
    };
    await PushService.instance.start();

    Log.d("[Main][main]: Initializing notification service");
    final notificationService = NotificationService();
    await notificationService.initialize();
    Log.i("[Main][main]: Notification service initialization completed");

    Log.d("[Main][main]: Creating service instances");
    final bookmarkRepository = BookmarkServices();
    final newsService = NewsService();
    Log.d("[Main][main]: Service instances created successfully");

    Log.d("[Main][main]: Setting preferred device orientations");
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    Log.d("[Main][main]: Device orientations set to portrait only");

    Log.i(
      "[Main][main]: All initialization completed successfully, starting app",
    );
    Log.d("[Main][main]: Setting up deep linking");

    // Initialize deep linking
    final appLinks = AppLinks();
    String? initialLink;

    // Handle initial link
    try {
      initialLink = await appLinks.getInitialLinkString();
      if (initialLink != null) {
        Log.d("[Main][DeepLink]: Initial link received: $initialLink");
      }
    } catch (e) {
      Log.e("[Main][DeepLink]: Error getting initial link", e);
    }

    // Read the saved theme (light/dark) before the first frame, so the splash
    // and everything after it opens the way the user left it.
    await ThemeService.instance.init();
    final savedTheme = await ThemeService.instance.loadTheme();

    Log.d("[Main][main]: Setting up widget tree with providers and blocs");

    runApp(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: newsService),
          RepositoryProvider.value(value: bookmarkRepository),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (context) {
                Log.d("[Main][BlocProvider]: Creating NewsBloc");
                return NewsBloc(newsService: newsService);
              },
            ),
            BlocProvider(
              create: (context) {
                Log.d("[Main][BlocProvider]: Creating BookmarkBloc");
                return BookmarkBloc(bookmarkRepository);
              },
            ),
            BlocProvider(
              create: (context) {
                Log.d("[Main][BlocProvider]: Creating UserProfileCubit");
                return UserProfileCubit();
              },
            ),
            BlocProvider(
              create: (context) {
                Log.d(
                  "[Main][BlocProvider]: Creating ThemeCubit and initializing theme",
                );
                return ThemeCubit(initialTheme: savedTheme);
              },
            ),
            // Locale cubit for language selection (keep localization)
            BlocProvider(
              create: (context) {
                Log.d("[Main][BlocProvider]: Creating LocaleCubit");
                return LocaleCubit();
              },
            ),
          ],
          child: DeepLinkHandler(
            appLinks: appLinks,
            initialLink: initialLink,
            child: const MyApp(),
          ),
        ),
      ),
    );

    Log.i("[Main][main]: App started successfully, runApp() executed");
  } catch (error, stackTrace) {
    Log.e(
      "[Main][main]: Critical error during app initialization",
      error,
      stackTrace,
    );
    // You might want to show an error screen or handle this gracefully
    rethrow;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    Log.d("[Main][MyApp]: Building app widget tree");

    // UPDATED: Wrap with BlocBuilder to react to theme changes and listen to LocaleCubit
    return BlocBuilder<ThemeCubit, ThemeState>(
      builder: (context, themeState) {
        Log.d(
          "[Main][MyApp]: Building MaterialApp with theme: ${themeState.currentTheme.name}",
        );
        return BlocBuilder<LocaleCubit, LocaleState>(
          builder: (context, localeState) {
            Locale? appLocale;
            if (localeState is LocaleLoaded) appLocale = localeState.locale;

            return MaterialApp.router(
              title: 'BlyFt',
              debugShowCheckedModeBanner: false,
              routerConfig: _routes,
              // Apply dynamic theme from ThemeCubit
              theme: createAppTheme(themeState.currentTheme),
              locale: appLocale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            );
          },
        );
      },
    );
  }
}

class DeepLinkHandler extends StatefulWidget {
  final AppLinks appLinks;
  final String? initialLink;
  final Widget child;

  const DeepLinkHandler({
    super.key,
    required this.appLinks,
    this.initialLink,
    required this.child,
  });

  @override
  State<DeepLinkHandler> createState() => _DeepLinkHandlerState();
}

class _DeepLinkHandlerState extends State<DeepLinkHandler> {
  @override
  void initState() {
    super.initState();
    _handleInitialLink();
    _listenForLinks();
  }

  void _handleInitialLink() {
    if (widget.initialLink != null) {
      _handleDeepLink(widget.initialLink!);
    }
  }

  void _listenForLinks() {
    widget.appLinks.uriLinkStream.listen(
      (uri) {
        Log.d("[DeepLink]: Received link: $uri");
        _handleDeepLink(uri.toString());
      },
      onError: (err) {
        Log.e("[DeepLink]: Error receiving link", err);
      },
    );
  }

  void _handleDeepLink(String link) {
    try {
      final uri = Uri.parse(link);
      Log.d("[DeepLink]: Parsed URI: $uri");

      final id = sharedArticleId(uri);
      if (id == null) {
        Log.d("[DeepLink]: Ignoring non-share link: $link");
        return;
      }
      Log.d("[DeepLink]: Navigating to shared news with id: $id");
      // Use a post-frame callback to ensure the widget tree is built
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          try {
            _routes.go('/share?id=$id');
          } catch (e, st) {
            Log.e('[DeepLink]: Failed to navigate via _routes.go', e, st);
          }
        }
      });
    } catch (e) {
      Log.e("[DeepLink]: Error handling deep link: $link", e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
