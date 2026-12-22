import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Colours for the sign-in flow (login, sign-up, forgot password, email
/// verification). Brand colours stay the same in both modes; surfaces, text
/// and field colours follow the app's light/dark setting.
@immutable
class AuthPalette {
  const AuthPalette._({
    required this.isDark,
    required this.bgStart,
    required this.bgEnd,
    required this.panelTop,
    required this.panelBottom,
    required this.text,
    required this.mutedText,
    required this.hint,
    required this.iconIdle,
    required this.fieldFill,
    required this.fieldBorder,
    required this.fieldBorderFilled,
    required this.divider,
    required this.track,
    required this.buttonTop,
    required this.buttonBottom,
    required this.buttonBorder,
    required this.buttonBorderStrong,
    required this.glow,
    required this.logoAsset,
    required this.accent,
    required this.disabledFill,
    required this.disabledText,
    required this.buttonGlow,
    required this.ctaStart,
    required this.ctaEnd,
    required this.ctaText,
    required this.ctaShadow,
    required this.tileStart,
    required this.tileEnd,
    required this.bubbleAStart,
    required this.bubbleAEnd,
    required this.bubbleBStart,
    required this.bubbleBEnd,
    required this.particle,
    this.panelShadow,
  });

  final bool isDark;
  final Color bgStart;
  final Color bgEnd;
  final Color panelTop;
  final Color panelBottom;
  final Color text;
  final Color mutedText;
  final Color hint;
  final Color iconIdle;
  final Color fieldFill;
  final Color fieldBorder;
  final Color fieldBorderFilled;
  final Color divider;
  final Color track;
  final Color buttonTop;
  final Color buttonBottom;
  final Color buttonBorder;
  final Color buttonBorderStrong;

  /// Soft background blobs / particles.
  final Color glow;

  /// The logo is the same in both modes: white mark on the navy tile.
  final String logoAsset;

  /// Links and small accents (cyan is too light to read on white).
  final Color accent;

  /// Primary button while it can't be pressed yet.
  final Color disabledFill;
  final Color disabledText;

  /// Primary button (Login, Create account, …): deep royal blue, a touch
  /// brighter in dark mode so it stands out on the navy background.
  final Color ctaStart;
  final Color ctaEnd;
  final Color ctaText;
  final Color ctaShadow;

  /// Strength (0–1) of the shadow under the primary button.
  final double buttonGlow;

  /// Lifts the form panel off the background in light mode.
  final List<BoxShadow>? panelShadow;

  /// Logo tile behind the white mark: navy in dark mode, graphite in light.
  final Color tileStart;
  final Color tileEnd;

  /// Soft background bubbles (centre colour → edge colour) and particles.
  final Color bubbleAStart;
  final Color bubbleAEnd;
  final Color bubbleBStart;
  final Color bubbleBEnd;
  final Color particle;

  // Brand colours (same in both modes).
  static const Color primaryA = Color(0xFF3D4DFF);
  static const Color primaryB = Color(0xFF29C0FF);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFF87171);

  static const AuthPalette dark = AuthPalette._(
    isDark: true,
    bgStart: Color(0xFF070B14),
    bgEnd: Color(0xFF0E1624),
    panelTop: Color(0xFF0F1724),
    panelBottom: Color(0xFF111827),
    text: Colors.white,
    mutedText: Color(0xFF9AA8BF),
    hint: Color(0x66FFFFFF),
    iconIdle: Colors.white54,
    fieldFill: Color(0xFF0B131A),
    fieldBorder: Color(0xFF1F2937),
    fieldBorderFilled: Color(0xFF374151),
    divider: Color(0x1AFFFFFF),
    track: Color(0x1AFFFFFF),
    buttonTop: Color(0xFF0D1117),
    buttonBottom: Color(0xFF161B22),
    buttonBorder: Color(0x14FFFFFF),
    buttonBorderStrong: Color(0x26FFFFFF),
    glow: Color(0xFF29C0FF),
    logoAsset: 'assets/logos/BlyFt_white.png',
    accent: Color(0xFF6C9BFF),
    disabledFill: Color(0xFF1F2937),
    disabledText: Color(0xFF6B7280),
    buttonGlow: 0.0,
    // One flat blue, no gradient, no coloured glow.
    ctaStart: Color(0xFF3B6FE0),
    ctaEnd: Color(0xFF3B6FE0),
    ctaText: Colors.white,
    ctaShadow: Colors.black,
    tileStart: Color(0xFF121843),
    tileEnd: Color(0xFF11273A),
    // Same as before this change: faint indigo / cyan.
    bubbleAStart: Color(0x143B6FE0),
    bubbleAEnd: Color(0x053B6FE0),
    bubbleBStart: Color(0x0F6C9BFF),
    bubbleBEnd: Color(0x026C9BFF),
    particle: Color(0xFF6C9BFF),
  );

  static const AuthPalette light = AuthPalette._(
    isDark: false,
    bgStart: Color(0xFFF8FAFC),
    bgEnd: Color(0xFFF1F5F9),
    panelTop: Colors.white,
    panelBottom: Colors.white,
    text: Color(0xFF0F172A),
    mutedText: Color(0xFF64748B),
    hint: Color(0xFF94A3B8),
    iconIdle: Color(0xFF94A3B8),
    fieldFill: Colors.white,
    fieldBorder: Color(0xFFE2E8F0),
    fieldBorderFilled: Color(0xFFCBD5E1),
    divider: Color(0xFFE2E8F0),
    track: Color(0xFFE2E8F0),
    buttonTop: Colors.white,
    buttonBottom: Colors.white,
    buttonBorder: Color(0xFFE2E8F0),
    buttonBorderStrong: Color(0xFFCBD5E1),
    glow: Color(0xFF3D4DFF),
    logoAsset: 'assets/logos/BlyFt_white.png',
    accent: Color(0xFF2F4FBF),
    disabledFill: Color(0xFFE2E8F0),
    disabledText: Color(0xFF94A3B8),
    buttonGlow: 0.0,
    ctaStart: Color(0xFF1F2F5C),
    ctaEnd: Color(0xFF1F2F5C),
    ctaText: Colors.white,
    ctaShadow: Color(0xFF1F2F5C),
    tileStart: Color(0xFF1F2F5C),
    tileEnd: Color(0xFF16213F),
    // Barely-there soft glows, same idea as dark mode.
    bubbleAStart: Color(0x182F4FBF),
    bubbleAEnd: Color(0x082F4FBF),
    bubbleBStart: Color(0x122F4FBF),
    bubbleBEnd: Color(0x042F4FBF),
    particle: Color(0xFF2F4FBF),
    panelShadow: [
      BoxShadow(
        color: Color(0x0F0F172A),
        blurRadius: 24,
        offset: Offset(0, -6),
      ),
    ],
  );

  /// Status-bar icons that stay readable on this background.
  SystemUiOverlayStyle get overlayStyle =>
      (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent);

  /// Follows the app theme (and rebuilds the caller when it changes).
  static AuthPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Sun/moon button that switches the app between light and dark mode.
/// Uses the same saved setting as Settings → Dark mode.
class AuthThemeToggle extends StatelessWidget {
  const AuthThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    final label = p.isDark ? l10n.switchToLightMode : l10n.switchToDarkMode;
    return Tooltip(
      message: label,
      child: Material(
        color: p.text.withAlpha(p.isDark ? 20 : 12),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          enableFeedback: false,
          onTap: () {
            HapticFeedback.lightImpact();
            context.read<ThemeCubit>().toggleDarkMode(!p.isDark);
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder:
                  (child, anim) => RotationTransition(
                    turns: Tween(begin: 0.75, end: 1.0).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
              child: Icon(
                p.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                key: ValueKey(p.isDark),
                size: 20,
                color: p.text,
                semanticLabel: label,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text link used on every sign-in screen ("Forgot password?", "Create
/// account", "Login", "Back to login"). Every tap target on these screens
/// behaves the same way: a visible press highlight over the whole target, a
/// light haptic tap and no system click sound.
class AuthLink extends StatelessWidget {
  const AuthLink({
    super.key,
    required this.onTap,
    required this.child,
    this.padding = const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
  });

  final VoidCallback onTap;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        enableFeedback: false,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Background bubble for the sign-in screens: a soft radial glow.
class AuthBubble extends StatelessWidget {
  const AuthBubble({
    super.key,
    required this.diameter,
    required this.palette,
    required this.center,
    required this.radius,
    required this.start,
    required this.end,
    required this.stops,
    this.flip = false,
  });

  final double diameter;
  final AuthPalette palette;
  final Alignment center;
  final double radius;
  final Color start;
  final Color end;
  final List<double> stops;
  final bool flip;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(diameter / 2),
        gradient: RadialGradient(
          center: center,
          radius: radius,
          colors: [start, end, Colors.transparent],
          stops: stops,
        ),
      ),
    );
  }
}
