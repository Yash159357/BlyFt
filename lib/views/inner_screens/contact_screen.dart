import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/utils/logger.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// "Contact us": reached from the (i) button on the feed.
///
/// Same look as the sign-in and onboarding screens: flat cards on the shared
/// background, one accent colour (the user's theme), no glass or glow.
class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  void _copy(BuildContext context, String value, String what) {
    Log.i('CONTACT_SCREEN: Copied $what');
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: value));
    final p = AuthPalette.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '$what copied',
            style: TextStyle(color: p.bgStart, fontWeight: FontWeight.w600),
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: p.text,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: p.bgStart,
      body: OnboardingBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: [
              Row(
                children: [
                  ScreenBackButton(onTap: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                l10n.contactUs,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: p.text,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.supportContactMessage,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: p.mutedText,
                ),
              ),
              const SizedBox(height: 28),
              _ContactCard(
                name: 'Samarth Sharma',
                role: l10n.coDeveloper,
                email: 'saysamarth26@gmail.com',
                phone: '+91 8800894252',
                emailLabel: l10n.email,
                phoneLabel: l10n.phone,
                onCopy: (v, what) => _copy(context, v, what),
              ),
              const SizedBox(height: 14),
              _ContactCard(
                name: 'Yash',
                role: l10n.coDeveloper,
                email: 'yashmalihan3@gmail.com',
                phone: '+91 8882462047',
                emailLabel: l10n.email,
                phoneLabel: l10n.phone,
                onCopy: (v, what) => _copy(context, v, what),
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: p.mutedText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.responseTimeMessage,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: p.mutedText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.name,
    required this.role,
    required this.email,
    required this.phone,
    required this.emailLabel,
    required this.phoneLabel,
    required this.onCopy,
  });

  final String name;
  final String role;
  final String email;
  final String phone;
  final String emailLabel;
  final String phoneLabel;
  final void Function(String value, String what) onCopy;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final initials = name.split(' ').map((n) => n[0]).take(2).join();
    return Container(
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.fieldBorder),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [p.tileStart, p.tileEnd],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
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
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        role,
                        style: TextStyle(fontSize: 13, color: p.mutedText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.divider),
          _Row(
            icon: Icons.mail_outline_rounded,
            label: emailLabel,
            value: email,
            onTap: () => onCopy(email, emailLabel),
          ),
          Divider(height: 1, indent: 16, endIndent: 16, color: p.divider),
          _Row(
            icon: Icons.phone_outlined,
            label: phoneLabel,
            value: phone,
            onTap: () => onCopy(phone, phoneLabel),
            last: true,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Semantics(
      button: true,
      label: '$label $value',
      hint: 'Copy',
      child: InkWell(
        onTap: onTap,
        borderRadius:
            last
                ? const BorderRadius.vertical(bottom: Radius.circular(16))
                : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 18, color: p.mutedText),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
              ),
              Icon(Icons.copy_rounded, size: 16, color: p.iconIdle),
            ],
          ),
        ),
      ),
    );
  }
}
