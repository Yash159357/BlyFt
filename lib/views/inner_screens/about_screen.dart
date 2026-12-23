import 'package:flutter/material.dart';
import 'package:blyft/utils/logger.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/common_widgets/particle_backdrop.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../l10n/app_localizations.dart';

class AboutUsScreen extends StatefulWidget {
  const AboutUsScreen({super.key});

  @override
  State<AboutUsScreen> createState() => _AboutUsScreenState();
}

bool _hasLoggedNavigated = false; // to prevent duplicate navigation logs

class _AboutUsScreenState extends State<AboutUsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    Log.i('ABOUT_SCREEN: initState started'); // <-- Added line
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    _fadeController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasLoggedNavigated) {
      _hasLoggedNavigated = true;
      Log.i('ABOUT_SCREEN: navigated to'); // <-- Added line
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _launchUrl(String url) async {
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;

    final features = [
      (
        Icons.auto_awesome_outlined,
        l10n.aiChatAssistant,
        l10n.discussArticlesChatbot,
      ),
      (Icons.article_outlined, l10n.curatedContent, l10n.newsReliableSources),
      (Icons.speed_rounded, l10n.realtimeUpdates, l10n.stayUpdatedLatestNews),
    ];

    return Scaffold(
      backgroundColor: p.bgStart,
      body: OnboardingBackground(
        child: Stack(
          children: [
            const ParticleBackdrop(height: 260),
            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    Row(
                      children: [
                        ScreenBackButton(onTap: () => Navigator.pop(context)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            l10n.aboutBlyft,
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
                    const SizedBox(height: 22),
                    _panel(
                      p,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _tile(Icons.newspaper_rounded),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  l10n.blyftNews,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: p.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'AI-Powered News Platform',
                            style: TextStyle(
                              color: brandOf(context),
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Stay informed with curated news from reliable sources. Our intelligent chatbot helps you understand and discuss articles in real-time.',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: p.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _label(p, l10n.features),
                    _panel(
                      p,
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < features.length; i++) ...[
                            if (i > 0)
                              Padding(
                                padding: const EdgeInsets.only(left: 70),
                                child: Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: p.divider,
                                ),
                              ),
                            _featureRow(
                              p,
                              features[i].$1,
                              features[i].$2,
                              features[i].$3,
                            ),
                          ],
                        ],
                      ),
                    ),
                    _label(p, l10n.developers),
                    _developerCard(
                      p,
                      name: 'Samarth Sharma',
                      role: 'Co-Developer',
                      portfolioUrl: 'https://saysamarth.netlify.app/',
                      linkedinUrl: 'https://www.linkedin.com/in/saysamarth/',
                    ),
                    const SizedBox(height: 12),
                    _developerCard(
                      p,
                      name: 'Yash',
                      role: 'Co-Developer',
                      portfolioUrl:
                          'https://portfolio-yash-914981.netlify.app/',
                      linkedinUrl: 'https://www.linkedin.com/in/yash-kumar101/',
                    ),
                    const SizedBox(height: 28),
                    Center(
                      child: Text(
                        'Version 1.0.0 • Built with Flutter',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.mutedText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: Text(
                        'Created for news consumption and educational purposes.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: p.hint),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(AuthPalette p, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 26, 0, 10),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
        color: p.mutedText,
      ),
    ),
  );

  Widget _panel(
    AuthPalette p, {
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(18),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.fieldBorder),
      ),
      child: child,
    );
  }

  Widget _tile(IconData icon) {
    final brand = brandOf(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: brand.withAlpha(31),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 21, color: brand),
    );
  }

  Widget _featureRow(AuthPalette p, IconData icon, String title, String body) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          _tile(icon),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(fontSize: 12.5, color: p.mutedText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _developerCard(
    AuthPalette p, {
    required String name,
    required String role,
    required String portfolioUrl,
    required String linkedinUrl,
  }) {
    final brand = brandOf(context);
    return _panel(
      p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: p.tileStart,
                child: Text(
                  name.split(' ').map((n) => n[0]).take(2).join(),
                  style: TextStyle(
                    color: p.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    Text(
                      role,
                      style: TextStyle(fontSize: 12.5, color: p.mutedText),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _linkButton(
                  p,
                  label: 'Portfolio',
                  icon: Icons.language_rounded,
                  color: brand,
                  onTap: () => _launchUrl(portfolioUrl),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _linkButton(
                  p,
                  label: 'LinkedIn',
                  icon: Icons.work_outline_rounded,
                  color: p.text,
                  onTap: () => _launchUrl(linkedinUrl),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _linkButton(
    AuthPalette p, {
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.fieldBorderFilled),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
