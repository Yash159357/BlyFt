import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/controller/services/tutorial_service.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/news_category.dart';
import 'package:blyft/models/theme_model.dart';
import 'package:blyft/utils/logger.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

void logEvent(String event) => Log.d('[INTRO_SCREEN] $event');

/// First thing a new account sees (email or Google, the same for both):
/// a few slides about the app, then light/dark mode and a theme colour.
/// Closes itself (pop) when done so the next onboarding step can follow.
class IntroductionScreen extends StatefulWidget {
  const IntroductionScreen({super.key});

  @override
  State<IntroductionScreen> createState() => _IntroductionScreenState();
}

class _IntroductionScreenState extends State<IntroductionScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _showThemeStep = false;
  late AppTheme _selected;
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialised) {
      _initialised = true;
      // Start from what the user already chose on the sign-in screens.
      _selected = context.read<ThemeCubit>().state.currentTheme;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<IntroPage> _pages(AppLocalizations l10n) => [
    IntroPage(
      title: l10n.welcomeToBrevity,
      subtitle: l10n.yourSmartNewsCompanion,
      description:
          'Skip the long reads, not the knowledge. Get straight to the point with intelligent, 60-word summaries of the world\'s top stories.',
      icon: Icons.newspaper_outlined,
    ),
    IntroPage(
      title: l10n.aFeedJustForYou,
      subtitle: l10n.tailoredToYourTastes,
      description:
          'Like and dislike stories to shape your personal news feed. The more you engage, the smarter it gets.',
      icon: Icons.tune_outlined,
    ),
    IntroPage(
      title: l10n.aiPoweredInsights,
      subtitle: l10n.goBeyondHeadlines,
      description:
          'Have questions? Ask our AI assistant about any news story for detailed, context-aware answers.',
      icon: Icons.psychology_outlined,
    ),
    IntroPage(
      title: l10n.personalizeYourExperience,
      subtitle: l10n.themesAndCustomization,
      description:
          'Choose your preferred theme and customize your reading experience with multiple color options.',
      icon: Icons.palette_outlined,
    ),
  ];

  Future<void> _finish({bool applyTheme = true}) async {
    logEvent('finished');
    final cubit = context.read<ThemeCubit>();
    if (applyTheme) {
      // Mode is already applied live; this adds the colour the user picked.
      await cubit.changeTheme(
        _selected.copyWith(isDarkMode: cubit.state.currentTheme.isDarkMode),
      );
    }
    await TutorialService.completeTutorial();
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home/${NewsCategory.forYou.index}');
    }
  }

  void _setMode(bool dark) {
    if (AuthPalette.of(context).isDark == dark) return;
    HapticFeedback.selectionClick();
    context.read<ThemeCubit>().toggleDarkMode(dark);
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Scaffold(
      backgroundColor: p.bgStart,
      body: OnboardingBackground(
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOut,
            transitionBuilder:
                (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.03),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
            child:
                _showThemeStep
                    ? KeyedSubtree(
                      key: const ValueKey('theme'),
                      child: _themeStep(context, p),
                    )
                    : KeyedSubtree(
                      key: const ValueKey('slides'),
                      child: _slides(context, p),
                    ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- slides

  Widget _slides(BuildContext context, AuthPalette p) {
    final l10n = AppLocalizations.of(context)!;
    final pages = _pages(l10n);
    final isLast = _currentPage == pages.length - 1;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
            child: TextButton(
              onPressed: _skipSlides,
              child: Text(
                l10n.skip,
                style: TextStyle(
                  color: brandOf(context),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: pages.length,
            onPageChanged: (i) => setState(() => _currentPage = i),
            itemBuilder: (_, i) => _slide(pages[i], p),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: _currentPage == i ? 24 : 8,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _currentPage == i ? brandOf(context) : p.track,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              CtaButton(
                label: (isLast ? l10n.customizeTheme : l10n.next).toUpperCase(),
                onPressed: () {
                  if (isLast) {
                    setState(() => _showThemeStep = true);
                  } else {
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Skip only the slides: the theme step is still worth a look.
  void _skipSlides() => setState(() => _showThemeStep = true);

  Widget _slide(IntroPage page, AuthPalette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.tileStart, p.tileEnd],
              ),
              boxShadow:
                  p.isDark
                      ? null
                      : [
                        BoxShadow(
                          color: p.tileStart.withAlpha(46),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
            ),
            child: Icon(page.icon, color: Colors.white, size: 44),
          ),
          const SizedBox(height: 36),
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 32,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: p.text,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            page.subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: brandOf(context),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            page.description,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.55, color: p.mutedText),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ theme step

  Widget _themeStep(BuildContext context, AuthPalette p) {
    final l10n = AppLocalizations.of(context)!;
    final cubit = context.watch<ThemeCubit>();
    final isDark = cubit.state.currentTheme.isDarkMode;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => setState(() => _showThemeStep = false),
                  icon: Icon(Icons.arrow_back_rounded, color: p.text),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Customize Your\nExperience',
                style: TextStyle(
                  fontSize: 30,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.chooseThemeAndMode,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: p.mutedText,
                ),
              ),
              const SizedBox(height: 28),
              _label(l10n.mode, p),
              Row(
                children: [
                  Expanded(
                    child: _ModeTile(
                      label: l10n.darkMode,
                      icon: Icons.dark_mode_rounded,
                      selected: isDark,
                      onTap: () => _setMode(true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ModeTile(
                      label: l10n.lightMode,
                      icon: Icons.light_mode_rounded,
                      selected: !isDark,
                      onTap: () => _setMode(false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              _label(l10n.themeColor, p),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final t in AppTheme.availableThemes)
                    _Swatch(
                      color: t.copyWith(isDarkMode: AuthPalette.of(context).isDark).primaryColor,
                      name: t.name,
                      selected: t.name == _selected.name,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selected = t);
                        // Apply right away so every screen after this one
                        // (and this one) already shows the chosen colour.
                        context.read<ThemeCubit>().changeTheme(
                          t.copyWith(
                            isDarkMode: AuthPalette.of(context).isDark,
                          ),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: 28),
              _preview(l10n, p),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: CtaButton(
            label: l10n.getStarted.toUpperCase(),
            onPressed: _finish,
          ),
        ),
      ],
    );
  }

  Widget _label(String text, AuthPalette p) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: p.mutedText,
      ),
    ),
  );

  Widget _preview(AppLocalizations l10n, AuthPalette p) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                l10n.preview,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
              const Spacer(),
              Text(
                _selected.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _selected.copyWith(isDarkMode: p.isDark).primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _selected.copyWith(isDarkMode: p.isDark).primaryColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.article_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.sampleNewsArticle,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.newsCardPreview,
                      style: TextStyle(fontSize: 12, color: p.mutedText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final brand = brandOf(context);
    final fg = selected ? onBrand : p.text;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 76,
          decoration: BoxDecoration(
            color: selected ? brand : p.fieldFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? brand : p.fieldBorder),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg, size: 24),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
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

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? p.text : Colors.transparent,
              width: 2,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child:
                selected
                    ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 20,
                    )
                    : null,
          ),
        ),
      ),
    );
  }
}

class IntroPage {
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;

  IntroPage({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
  });
}
