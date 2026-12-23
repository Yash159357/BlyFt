import 'dart:math';
import 'dart:ui';

import 'package:blyft/controller/cubit/user_profile/user_profile_cubit.dart';
import 'package:blyft/controller/cubit/user_profile/user_profile_state.dart';
import 'package:blyft/controller/services/auth_service.dart';
import 'package:blyft/controller/services/review_repository.dart';
import 'package:blyft/controller/services/tutorial_service.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/common_appbar.dart'
    show ParticlesPainter;
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/inner_screens/profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../controller/cubit/theme/theme_cubit.dart';
import '../../controller/cubit/theme/theme_state.dart';
import '../../controller/cubit/locale/locale_cubit.dart';
import '../../controller/cubit/locale/locale_state.dart';
import '../../controller/services/notification_service.dart';
import '../../models/news_category.dart';
import '../../models/theme_model.dart';
import 'package:blyft/views/common_widgets/user_initials.dart';

class CircularTimePicker extends StatefulWidget {
  final String initialTime;
  final Color themeColor;
  final Function(String) onTimeChanged;

  const CircularTimePicker({
    super.key,
    required this.initialTime,
    required this.themeColor,
    required this.onTimeChanged,
  });

  @override
  State<CircularTimePicker> createState() => _CircularTimePickerState();
}

class _CircularTimePickerState extends State<CircularTimePicker> {
  late int _selectedHour;
  late int _selectedMinute;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    final timeParts = widget.initialTime.split(':');
    _selectedHour = int.parse(timeParts[0]);
    _selectedMinute = int.parse(timeParts[1]);
    _updateAngleFromTime();
  }

  void _updateAngleFromTime() {
    // Convert time to angle (24-hour format, 15 degrees per hour, 0.25 degrees per minute)
  }

  void _updateTimeFromAngle(double angle) {
    // Convert angle back to time
    double degrees = angle * 180 / pi;
    double totalMinutes = degrees / 0.25; // 0.25 degrees per minute (360/1440)
    int hour = (totalMinutes / 60).floor() % 24;
    int minute = (totalMinutes % 60).round();

    // Round minute to nearest 5 minutes
    minute = ((minute / 5).round() * 5) % 60;

    if (hour != _selectedHour || minute != _selectedMinute) {
      setState(() {
        _selectedHour = hour;
        _selectedMinute = minute;
      });
      final timeString =
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
      widget.onTimeChanged(timeString);
      HapticFeedback.lightImpact(); // Haptic feedback
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onPanStart: (details) {
        setState(() => _isDragging = true);
        _handleDrag(details.localPosition, Size(200, 200));
      },
      onPanUpdate: (details) {
        _handleDrag(details.localPosition, Size(200, 200));
      },
      onPanEnd: (details) {
        setState(() => _isDragging = false);
      },
      child: Container(
        width: 200,
        height: 200,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AuthPalette.of(context).fieldFill,
          boxShadow: [
            BoxShadow(
              color: widget.themeColor.withAlpha(50),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: CustomPaint(
          painter: _ClockPainter(
            selectedHour: _selectedHour,
            selectedMinute: _selectedMinute,
            themeColor: widget.themeColor,
            isDragging: _isDragging,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_selectedHour.toString().padLeft(2, '0')}:${_selectedMinute.toString().padLeft(2, '0')}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color:
                        _isDragging
                            ? widget.themeColor
                            : theme.colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _selectedHour < 12 ? 'AM' : 'PM',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withAlpha(150),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handleDrag(Offset position, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final angle = (position - center).direction;
    _updateTimeFromAngle(angle);
  }
}

class _ClockPainter extends CustomPainter {
  final int selectedHour;
  final int selectedMinute;
  final Color themeColor;
  final bool isDragging;

  _ClockPainter({
    required this.selectedHour,
    required this.selectedMinute,
    required this.themeColor,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;

    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;

    // Draw hour markers
    for (int i = 0; i < 24; i++) {
      final angle = (i * 15) * (pi / 180); // 15 degrees per hour
      final markerLength =
          i % 6 == 0 ? 15.0 : 8.0; // Longer markers every 6 hours
      final startPoint =
          center +
          Offset(
            cos(angle) * (radius - markerLength),
            sin(angle) * (radius - markerLength),
          );
      final endPoint =
          center + Offset(cos(angle) * radius, sin(angle) * radius);

      paint.color = i == selectedHour ? themeColor : Colors.grey.withAlpha(100);
      paint.strokeWidth = i == selectedHour ? 3 : 2;
      canvas.drawLine(startPoint, endPoint, paint);
    }

    // Draw minute markers (every 5 minutes)
    paint.strokeWidth = 1;
    for (int i = 0; i < 60; i += 5) {
      final angle = i * 6 * (pi / 180); // 6 degrees per 5 minutes
      final startPoint =
          center + Offset(cos(angle) * (radius - 5), sin(angle) * (radius - 5));
      final endPoint =
          center + Offset(cos(angle) * radius, sin(angle) * radius);

      final isSelectedMinute = i == selectedMinute;
      paint.color = isSelectedMinute ? themeColor : Colors.grey.withAlpha(50);
      canvas.drawLine(startPoint, endPoint, paint);
    }

    // Draw selection indicator
    final selectedAngle =
        (selectedHour % 24) * 15 * (pi / 180) +
        selectedMinute * 0.25 * (pi / 180);
    final indicatorPaint =
        Paint()
          ..style = PaintingStyle.fill
          ..color = themeColor;

    final indicatorPosition =
        center +
        Offset(
          cos(selectedAngle) * (radius - 25),
          sin(selectedAngle) * (radius - 25),
        );

    canvas.drawCircle(indicatorPosition, isDragging ? 8 : 6, indicatorPaint);
  }

  @override
  bool shouldRepaint(_ClockPainter oldDelegate) {
    return oldDelegate.selectedHour != selectedHour ||
        oldDelegate.selectedMinute != selectedMinute ||
        oldDelegate.isDragging != isDragging;
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with TickerProviderStateMixin {
  String _selectedLanguage = 'English';
  bool _isReviewer = false;
  late AnimationController _animationController;
  late Animation<double> _animation;
  late AnimationController _particleAnimationController;
  bool _reminderEnabled = false;
  String _reminderTime = '09:00';
  final NotificationService _notificationService = NotificationService();

  @override
  void initState() {
    super.initState();

    context.read<UserProfileCubit>().loadUserProfile();
    // Team members see the review queue; everyone else never sees the row.
    ReviewRepository().isReviewer().then((v) {
      if (mounted && v) setState(() => _isReviewer = true);
    });

    // Load current language from LocaleCubit
    final localeCubit = context.read<LocaleCubit>();
    _selectedLanguage = localeCubit.getCurrentLanguageName();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();

    _particleAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();

    _initializeNotifications();
  }

  Future<void> _initializeNotifications() async {
    await _notificationService.initialize();
    final enabled = await _notificationService.isReminderEnabled();
    final time = await _notificationService.getReminderTime();
    setState(() {
      _reminderEnabled = enabled;
      _reminderTime = time;
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _particleAnimationController.dispose();
    super.dispose();
  }

  void _showLanguageDialog() {
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder:
          (context) => BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: AuthPalette.of(context).panelTop,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AuthPalette.of(context).fieldBorder,
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 5,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.selectLanguage,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 15),
                    Container(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.4,
                      ),
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildLanguageOption('English'),
                            _buildLanguageOption('Spanish'),
                            _buildLanguageOption('French'),
                            _buildLanguageOption('German'),
                            _buildLanguageOption('Hindi'),
                            _buildLanguageOption('Chinese'),
                            _buildLanguageOption('Japanese'),
                            _buildLanguageOption('Russian'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  Widget _buildLanguageOption(String language) {
    final isSelected = _selectedLanguage == language;
    final theme = Theme.of(context);
    return BlocBuilder<ThemeCubit, ThemeState>(
      builder: (context, themeState) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
          decoration: BoxDecoration(
            color:
                isSelected
                    ? themeState.currentTheme.primaryColor.withAlpha(
                      (0.1 * 255).toInt(),
                    )
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            title: Text(
              language,
              style: TextStyle(
                color:
                    isSelected
                        ? themeState.currentTheme.primaryColor
                        : theme.colorScheme.onSurface,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            trailing:
                isSelected
                    ? Icon(
                      Icons.check_circle,
                      color: themeState.currentTheme.primaryColor,
                    )
                    : null,
            onTap: () {
              setState(() => _selectedLanguage = language);
              // Update the app's locale using LocaleCubit
              context.read<LocaleCubit>().changeLocale(language);
              Navigator.pop(context);
            },
          ),
        );
      },
    );
  }

  void _showThemeColorPicker() {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder:
          (context) => BlocBuilder<ThemeCubit, ThemeState>(
            builder: (context, themeState) {
              return BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: Dialog(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AuthPalette.of(context).panelTop,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AuthPalette.of(context).fieldBorder,
                      ),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppLocalizations.of(context)!.selectTheme,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 15,
                          runSpacing: 15,
                          alignment: WrapAlignment.center,
                          children:
                              AppTheme.availableThemes.map((appTheme) {
                                final isSelected =
                                    themeState.currentTheme.name ==
                                    appTheme.name;
                                return GestureDetector(
                                  onTap: () {
                                    context.read<ThemeCubit>().changeTheme(
                                      appTheme.copyWith(
                                        isDarkMode:
                                            themeState.currentTheme.isDarkMode,
                                      ),
                                    );
                                    Navigator.pop(context);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    height: 50,
                                    width: 50,
                                    decoration: BoxDecoration(
                                      color: appTheme.primaryColor,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color:
                                            isSelected
                                                ? theme.colorScheme.onSurface
                                                : Colors.transparent,
                                        width: 3,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: appTheme.primaryColor
                                              .withAlpha(100),
                                          blurRadius: isSelected ? 12 : 5,
                                          spreadRadius: isSelected ? 2 : 0,
                                        ),
                                      ],
                                    ),
                                    child:
                                        isSelected
                                            ? Icon(
                                              Icons.check,
                                              color:
                                                  theme.colorScheme.onPrimary,
                                            )
                                            : null,
                                  ),
                                );
                              }).toList(),
                        ),
                        const SizedBox(height: 20),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Close',
                            style: TextStyle(
                              color: themeState.currentTheme.primaryColor,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
    );
  }

  void _confirmDeleteProfile() {
    final theme = Theme.of(context);
    final TextEditingController passwordController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                  child: Dialog(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AuthPalette.of(context).panelTop,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AuthPalette.of(context).fieldBorder,
                        ),
                      ),
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: Color.fromARGB(255, 198, 48, 37),
                            size: 60,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppLocalizations.of(context)!.deleteAccount,
                            style: const TextStyle(
                              color: Color.fromARGB(255, 198, 48, 37),
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppLocalizations.of(context)!.deleteAccountWarning,
                            style: theme.textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),

                          // Password input field (shown for all users, but server will determine if needed)
                          TextField(
                            controller: passwordController,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: 'Enter your password to confirm',
                              hintText: 'Password',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              prefixIcon: const Icon(Icons.lock),
                            ),
                          ),

                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              ElevatedButton(
                                onPressed:
                                    isLoading
                                        ? null
                                        : () => Navigator.pop(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.grey.shade700,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: Text(
                                  AppLocalizations.of(context)!.cancel,
                                ),
                              ),
                              ElevatedButton(
                                onPressed:
                                    isLoading
                                        ? null
                                        : () async {
                                          final password =
                                              passwordController.text.trim();

                                          setState(() {
                                            isLoading = true;
                                          });

                                          try {
                                            await AuthService().deleteAccount(
                                              password:
                                                  password.isEmpty
                                                      ? null
                                                      : password,
                                              context: context,
                                            );

                                            // If we reach here, deletion was successful
                                            // The AuthService will handle navigation
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                            }
                                          } catch (e) {
                                            setState(() {
                                              isLoading = false;
                                            });

                                            if (context.mounted) {
                                              String errorMessage =
                                                  e.toString();
                                              // Remove "Exception: " prefix if present
                                              if (errorMessage.startsWith(
                                                'Exception: ',
                                              )) {
                                                errorMessage = errorMessage
                                                    .substring(11);
                                              }

                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(errorMessage),
                                                  backgroundColor: Colors.red,
                                                  duration: const Duration(
                                                    seconds: 3,
                                                  ),
                                                ),
                                              );
                                            }
                                          }
                                        },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color.fromARGB(
                                    255,
                                    198,
                                    48,
                                    37,
                                  ),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child:
                                    isLoading
                                        ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  Colors.white,
                                                ),
                                          ),
                                        )
                                        : Text(
                                          AppLocalizations.of(
                                            context,
                                          )!.deleteAccount,
                                        ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
    );
  }

  bool _hasProfileImage(UserProfileState state, user) {
    return state.localProfileImage != null ||
        (user?.profileImageUrl != null && user!.profileImageUrl!.isNotEmpty);
  }

  ImageProvider? _getProfileImage(UserProfileState state, user) {
    if (state.localProfileImage != null) {
      return FileImage(state.localProfileImage!);
    }
    if (user?.profileImageUrl != null && user!.profileImageUrl!.isNotEmpty) {
      return NetworkImage(user.profileImageUrl!);
    }
    return null;
  }

  void _showTimePickerDialog() {
    final theme = Theme.of(context);
    final themeCubit = context.read<ThemeCubit>();

    showDialog(
      context: context,
      builder:
          (context) => BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: AuthPalette.of(context).panelTop,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AuthPalette.of(context).fieldBorder,
                  ),
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.setReminderTime,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 20),
                    CircularTimePicker(
                      initialTime: _reminderTime,
                      themeColor: themeCubit.currentTheme.primaryColor,
                      onTimeChanged: (time) {
                        setState(() {
                          _reminderTime = time;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(AppLocalizations.of(context)!.cancel),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            await _notificationService.setReminderTime(
                              _reminderTime,
                            );
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Reminder time set to $_reminderTime',
                                  ),
                                  backgroundColor:
                                      themeCubit.currentTheme.primaryColor,
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                themeCubit.currentTheme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(AppLocalizations.of(context)!.save),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  Future<void> _toggleReminderEnabled(bool enabled) async {
    if (enabled) {
      // Request permissions first
      final hasPermission = await _notificationService.requestPermissions();
      if (!hasPermission) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.notificationPermissionRequired,
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    await _notificationService.setReminderEnabled(enabled);
    setState(() {
      _reminderEnabled = enabled;
    });

    if (mounted) {
      final message =
          enabled
              ? AppLocalizations.of(
                context,
              )!.dailyRemindersEnabled(_reminderTime)
              : AppLocalizations.of(context)!.dailyRemindersDisabled;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: enabled ? Colors.green : Colors.orange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: p.bgStart,
      body: OnboardingBackground(
        child: BlocBuilder<ThemeCubit, ThemeState>(
          builder: (context, themeState) {
            return BlocBuilder<UserProfileCubit, UserProfileState>(
              builder: (context, state) {
                if (state.status == UserProfileStatus.error) {
                  return _errorView(p, state.errorMessage);
                }
                return Stack(
                  children: [
                    _particleHeader(p),
                    SafeArea(
                      child: Column(
                        children: [
                          _topBar(p, l10n),
                          Expanded(
                            child: FadeTransition(
                              opacity: _animation,
                              child: ListView(
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  32,
                                ),
                                children: _sections(p, l10n, themeState, state),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _errorView(AuthPalette p, String? message) {
    return SafeArea(
      child: Column(
        children: [
          _topBar(p, AppLocalizations.of(context)!),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: AuthPalette.error,
                      size: 44,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Error: $message',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.text, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Drifting particles behind the header, faded out so there is no seam.
  Widget _particleHeader(AuthPalette p) {
    final brand = brandOf(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 320,
      child: IgnorePointer(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback:
              (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.transparent],
                stops: [0.25, 1.0],
              ).createShader(rect),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      brand.withAlpha(p.isDark ? 70 : 28),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _particleAnimationController,
                builder:
                    (_, __) => CustomPaint(
                      painter: ParticlesPainter(
                        brand,
                        _particleAnimationController.value,
                      ),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(AuthPalette p, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          ScreenBackButton(onTap: () => Navigator.of(context).pop()),
          const SizedBox(width: 14),
          Text(
            l10n.settings,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: p.text,
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileHeader(
    AuthPalette p,
    ThemeState themeState,
    UserProfileState state,
  ) {
    final brand = brandOf(context);
    final loading = state.status == UserProfileStatus.loading;
    final hasImage = _hasProfileImage(state, state.user);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: brand.withAlpha(140), width: 2),
            ),
            child: CircleAvatar(
              radius: 40,
              backgroundColor: hasImage ? Colors.transparent : p.tileStart,
              backgroundImage: _getProfileImage(state, state.user),
              child:
                  loading
                      ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.mutedText,
                        ),
                      )
                      : !hasImage
                      ? Text(
                        userInitials(state.user?.displayName),
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      )
                      : null,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            state.user?.displayName ?? 'User',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: p.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            state.user?.email ?? '',
            style: TextStyle(fontSize: 13.5, color: p.mutedText),
          ),
        ],
      ),
    );
  }

  List<Widget> _sections(
    AuthPalette p,
    AppLocalizations l10n,
    ThemeState themeState,
    UserProfileState state,
  ) {
    final brand = brandOf(context);
    return [
      _profileHeader(p, themeState, state),
      _label(p, l10n.profile),
      _group(p, [
        _row(
          p,
          icon: Icons.person_outline_rounded,
          title: l10n.editProfile,
          subtitle: l10n.updatePersonalInfo,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              ),
        ),
        _row(
          p,
          icon: Icons.tune_rounded,
          title: l10n.yourFeed,
          subtitle: l10n.yourFeedSubtitle,
          onTap: () => context.push('/preferences'),
        ),
      ]),
      _label(p, l10n.appearance),
      _group(p, [
        _switchRow(
          p,
          icon: Icons.dark_mode_outlined,
          title: l10n.darkMode,
          value: themeState.currentTheme.isDarkMode,
          onChanged: (v) => context.read<ThemeCubit>().toggleDarkMode(v),
        ),
        _row(
          p,
          icon: Icons.palette_outlined,
          title: l10n.appTheme,
          subtitle: l10n.changeAppAccentColor,
          trailing: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: brand,
              shape: BoxShape.circle,
              border: Border.all(color: p.fieldBorderFilled, width: 2),
            ),
          ),
          onTap: _showThemeColorPicker,
        ),
      ]),
      _label(p, l10n.preferences),
      _group(p, [
        _row(
          p,
          icon: Icons.notifications_none_rounded,
          title: l10n.pushNotifications,
          subtitle: l10n.notifySettingsSubtitle,
          onTap: () => context.push('/notification-settings'),
        ),
        _switchRow(
          p,
          icon: Icons.bookmark_add_outlined,
          title: l10n.dailyBookmarkReminder,
          value: _reminderEnabled,
          onChanged: _toggleReminderEnabled,
        ),
        _row(
          p,
          icon: Icons.schedule_rounded,
          title: l10n.reminderTime,
          subtitle: _reminderTime,
          enabled: _reminderEnabled,
          onTap: _reminderEnabled ? _showTimePickerDialog : null,
        ),
        BlocBuilder<LocaleCubit, LocaleState>(
          builder: (context, localeState) {
            if (localeState is LocaleLoaded) {
              final current =
                  context.read<LocaleCubit>().getCurrentLanguageName();
              if (_selectedLanguage != current) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _selectedLanguage = current);
                });
              }
            }
            return _row(
              p,
              icon: Icons.language_rounded,
              title: l10n.language,
              subtitle: _selectedLanguage,
              onTap: _showLanguageDialog,
            );
          },
        ),
      ]),
      _label(p, l10n.app),
      _group(p, [
        _row(
          p,
          icon: Icons.ios_share_rounded,
          title: l10n.shareApp,
          subtitle: l10n.tellYourFriends,
          onTap: () => Share.share(l10n.shareAppMessage),
        ),
        _row(
          p,
          icon: Icons.school_outlined,
          title: l10n.replayTour,
          subtitle: l10n.replayTourSubtitle,
          onTap: () async {
            await TutorialService.replayHomeScreenTutorial();
            if (mounted) context.go('/home/${NewsCategory.forYou.index}');
          },
        ),
        _row(
          p,
          icon: Icons.star_outline_rounded,
          title: l10n.rateApp,
          subtitle: l10n.leaveFeedback,
          onTap: () {},
        ),
      ]),
      if (_isReviewer) ...[
        _label(p, l10n.teamSection),
        _group(p, [
          _row(
            p,
            icon: Icons.fact_check_outlined,
            title: l10n.reviewQueue,
            subtitle: l10n.reviewQueueSubtitle,
            onTap: () => context.push('/review'),
          ),
        ]),
      ],
      _label(p, l10n.contact),
      _group(p, [
        _row(
          p,
          icon: Icons.mail_outline_rounded,
          title: l10n.contactUs,
          subtitle: l10n.getInTouch,
          onTap: () => context.push('/contactUs'),
        ),
        _row(
          p,
          icon: Icons.info_outline_rounded,
          title: l10n.aboutUs,
          subtitle: l10n.learnMoreAboutUs,
          onTap: () => context.push('/aboutUs'),
        ),
      ]),
      _label(p, l10n.account),
      _group(p, [
        _row(
          p,
          icon: Icons.logout_rounded,
          title: l10n.logOut,
          subtitle: l10n.seeYouAgainSoon,
          onTap: () {
            // Go to splash first; it checks the auth state after sign-out.
            if (context.mounted) context.go('/splash');
            AuthService().signOut();
          },
        ),
        _row(
          p,
          icon: Icons.delete_outline_rounded,
          title: l10n.deleteAccount,
          subtitle: l10n.permanentlyEraseData,
          danger: true,
          onTap: _confirmDeleteProfile,
        ),
      ]),
    ];
  }

  Widget _label(AuthPalette p, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 0, 10),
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
  }

  /// One panel holding several rows, split by hairline dividers.
  Widget _group(AuthPalette p, List<Widget> rows) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(left: 70),
            child: Divider(height: 1, thickness: 1, color: p.divider),
          ),
        );
      }
      children.add(rows[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.fieldBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _iconTile(
    AuthPalette p,
    IconData icon, {
    bool danger = false,
    bool enabled = true,
  }) {
    final color =
        danger
            ? AuthPalette.error
            : enabled
            ? brandOf(context)
            : p.iconIdle;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withAlpha(31),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 21, color: color),
    );
  }

  Widget _row(
    AuthPalette p, {
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    bool danger = false,
    bool enabled = true,
  }) {
    final titleColor =
        danger
            ? AuthPalette.error
            : enabled
            ? p.text
            : p.mutedText;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _iconTile(p, icon, danger: danger, enabled: enabled),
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
                      color: titleColor,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12.5, color: p.mutedText),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ??
                Icon(Icons.chevron_right_rounded, size: 20, color: p.iconIdle),
          ],
        ),
      ),
    );
  }

  Widget _switchRow(
    AuthPalette p, {
    required IconData icon,
    required String title,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            _iconTile(p, icon),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
            ),
            Switch.adaptive(
              value: value,
              onChanged: (v) => onChanged(v),
              trackColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.selected)
                        ? brandOf(context)
                        : p.track,
              ),
              trackOutlineColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.selected)
                        ? Colors.transparent
                        : p.fieldBorderFilled,
              ),
              thumbColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.selected)
                        ? onBrand
                        : p.iconIdle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
