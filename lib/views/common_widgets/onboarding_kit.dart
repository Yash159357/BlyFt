import 'package:blyft/views/auth/auth_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared look for the screens a new user goes through after signing up
/// (intro, theme, "Make BlyFt yours"): the same palette, background and
/// buttons as the sign-in screens, in both light and dark mode.

/// The colour the user picked on the theme step. Everything interactive in
/// these screens follows it, so the flow already looks like their app.
Color brandOf(BuildContext context) => Theme.of(context).colorScheme.primary;

/// Text/icon colour on top of [brandOf].
const Color onBrand = Colors.white;

/// Soft gradient background with two faint bubbles, like the sign-in screens.
class OnboardingBackground extends StatelessWidget {
  const OnboardingBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.overlayStyle,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.bgStart, p.bgEnd],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: -120,
              top: -40,
              child: _Bubble(
                size: 340,
                start: p.bubbleAStart,
                end: p.bubbleAEnd,
              ),
            ),
            Positioned(
              right: -140,
              bottom: 120,
              child: _Bubble(
                size: 360,
                start: p.bubbleBStart,
                end: p.bubbleBEnd,
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size, required this.start, required this.end});

  final double size;
  final Color start;
  final Color end;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [start, end, Colors.transparent]),
        ),
      ),
    );
  }
}

/// The main button: one flat colour, like Login / Create account.
class CtaButton extends StatelessWidget {
  const CtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final enabled = onPressed != null && !loading;
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed:
            enabled
                ? () {
                  HapticFeedback.lightImpact();
                  onPressed!();
                }
                : null,
        style: ElevatedButton.styleFrom(
          enableFeedback: false,
          elevation: 0,
          backgroundColor: brandOf(context),
          foregroundColor: onBrand,
          disabledBackgroundColor: p.disabledFill,
          disabledForegroundColor: p.disabledText,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child:
            loading
                ? SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: const AlwaysStoppedAnimation<Color>(onBrand),
                  ),
                )
                : Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
      ),
    );
  }
}

/// A choice you can switch on and off (language, topic, mode).
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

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
        onTap:
            onTap == null
                ? null
                : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? brand : p.fieldFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? brand : p.fieldBorder,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected || icon != null) ...[
                Icon(
                  selected ? Icons.check_rounded : icon,
                  size: 16,
                  color: fg,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small square icon button used in screen headers (back, clear, …).
class ScreenIconButton extends StatelessWidget {
  const ScreenIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.fieldBorder),
            ),
            child: Icon(icon, size: 20, color: p.text),
          ),
        ),
      ),
    );
  }
}

/// Back button for screen headers.
class ScreenBackButton extends StatelessWidget {
  const ScreenBackButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ScreenIconButton(
    icon: Icons.arrow_back_rounded,
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onTap: onTap,
  );
}
