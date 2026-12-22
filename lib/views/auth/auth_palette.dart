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

  /// White mark on dark backgrounds, coloured mark on light ones.
  final String logoAsset;

  // Brand colours (same in both modes).
  static const Color primaryA = Color(0xFF3D4DFF);
  static const Color primaryB = Color(0xFF29C0FF);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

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
  );

  static const AuthPalette light = AuthPalette._(
    isDark: false,
    bgStart: Color(0xFFF4F7FC),
    bgEnd: Color(0xFFE6EDF9),
    panelTop: Colors.white,
    panelBottom: Color(0xFFF8FAFC),
    text: Color(0xFF0F172A),
    mutedText: Color(0xFF64748B),
    hint: Color(0xFF94A3B8),
    iconIdle: Color(0xFF64748B),
    fieldFill: Color(0xFFF1F5F9),
    fieldBorder: Color(0xFFE2E8F0),
    fieldBorderFilled: Color(0xFF94A3B8),
    divider: Color(0x1A0F172A),
    track: Color(0x140F172A),
    buttonTop: Colors.white,
    buttonBottom: Color(0xFFF8FAFC),
    buttonBorder: Color(0x1A0F172A),
    buttonBorderStrong: Color(0x290F172A),
    glow: Color(0xFF3D4DFF),
    logoAsset: 'assets/logos/blyft_colored.png',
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
          onTap: () => context.read<ThemeCubit>().toggleDarkMode(!p.isDark),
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
