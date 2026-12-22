import 'package:blyft/views/auth/auth_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One tappable row in an [showAppSheet].
class SheetOption extends StatelessWidget {
  const SheetOption({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.fieldFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.fieldBorder),
                ),
                child: Icon(icon, size: 20, color: p.text),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: p.iconIdle),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet in the app's look: flat panel, small handle, a title and a
/// list of [SheetOption]s. Same palette as the sign-in screens.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required String title,
  required List<Widget> options,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    elevation: 0,
    isScrollControlled: true,
    builder: (sheetContext) {
      final p = AuthPalette.of(sheetContext);
      return Container(
        decoration: BoxDecoration(
          color: p.panelTop,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: p.fieldBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.fieldBorderFilled,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: p.text,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ...options,
              ],
            ),
          ),
        ),
      );
    },
  );
}
