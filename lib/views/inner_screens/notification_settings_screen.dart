import 'package:blyft/controller/services/notification_settings_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/common_widgets/particle_backdrop.dart';
import 'package:blyft/views/common_widgets/settings_kit.dart';
import 'package:flutter/material.dart';

/// Settings → Push notifications: what we may send and when.
/// Every change is saved straight away; on failure it is rolled back.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key, this.repository});

  final NotificationSettingsRepository? repository;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  NotificationSettingsRepository get _repo =>
      widget.repository ?? NotificationSettingsRepository.instance;

  NotificationSettings? _settings;
  bool _loading = true;
  bool _sendingTest = false;
  String? _error;

  /// Quiet hours to restore when the switch is turned back on.
  int _lastQuietStart = 22;
  int _lastQuietEnd = 7;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await _repo.load();
      if (!mounted) return;
      setState(() {
        _settings = s;
        if (s.quietEnabled) {
          _lastQuietStart = s.quietStart;
          _lastQuietEnd = s.quietEnd;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _update(NotificationSettings next) async {
    final previous = _settings;
    setState(() => _settings = next);
    try {
      final saved = await _repo.save(next);
      if (mounted) setState(() => _settings = saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _settings = previous);
      _snack(AppLocalizations.of(context)!.notifySaveFailed);
    }
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String _hour(BuildContext context, int h) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay(hour: h, minute: 0),
        alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
      );

  Future<int?> _pickHour(int current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current, minute: 0),
      initialEntryMode: TimePickerEntryMode.dial,
    );
    return picked?.hour; // minutes are ignored: the server works in whole hours
  }

  Future<void> _sendTest() async {
    setState(() => _sendingTest = true);
    final l10n = AppLocalizations.of(context)!;
    try {
      await _repo.sendTest();
      if (mounted) _snack(l10n.notifyTestSent);
    } catch (e) {
      if (mounted) _snack(e.toString());
    } finally {
      if (mounted) setState(() => _sendingTest = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final p = AuthPalette.of(context);
    return Scaffold(
      backgroundColor: p.bgStart,
      body: OnboardingBackground(
        child: Stack(
          children: [
            const ParticleBackdrop(height: 240),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: Row(
                      children: [
                        ScreenBackButton(onTap: () => Navigator.pop(context)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            l10n.pushNotifications,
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
                  ),
                  Expanded(child: _body(context, l10n, p)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n, AuthPalette p) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(
          color: brandOf(context),
          strokeWidth: 3,
        ),
      );
    }
    final s = _settings;
    if (s == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.mutedText),
              ),
              const SizedBox(height: 16),
              CtaButton(label: l10n.retry, onPressed: _load),
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        SettingsLabel(l10n.notifyWhatToSend),
        SettingsGroup(
          rows: [
            SettingsSwitchRow(
              icon: Icons.bolt_rounded,
              title: l10n.notifyBreaking,
              subtitle: l10n.notifyBreakingDesc,
              value: s.breaking,
              onChanged: (v) => _update(s.copyWith(breaking: v)),
            ),
            SettingsSwitchRow(
              icon: Icons.wb_sunny_outlined,
              title: l10n.notifyDigest,
              subtitle: l10n.notifyDigestDesc,
              value: s.digest,
              onChanged: (v) => _update(s.copyWith(digest: v)),
            ),
            SettingsRow(
              icon: Icons.schedule_rounded,
              title: l10n.notifyDigestTime,
              enabled: s.digest,
              trailing: _timeChip(p, _hour(context, s.digestHour), s.digest),
              onTap: () async {
                final h = await _pickHour(s.digestHour);
                if (h != null && h != s.digestHour) {
                  _update(_settings!.copyWith(digestHour: h));
                }
              },
            ),
            SettingsSwitchRow(
              icon: Icons.update_rounded,
              title: l10n.notifyStoryUpdates,
              subtitle: l10n.notifyStoryUpdatesDesc,
              value: s.storyUpdates,
              onChanged: (v) => _update(s.copyWith(storyUpdates: v)),
            ),
          ],
        ),
        SettingsLabel(l10n.notifyWhen),
        SettingsGroup(
          rows: [
            SettingsSwitchRow(
              icon: Icons.bedtime_outlined,
              title: l10n.notifyQuietHours,
              subtitle: l10n.notifyQuietHoursDesc,
              value: s.quietEnabled,
              onChanged: (on) {
                if (on) {
                  _update(
                    s.copyWith(
                      quietStart: _lastQuietStart,
                      quietEnd: _lastQuietEnd,
                    ),
                  );
                } else {
                  _lastQuietStart = s.quietStart;
                  _lastQuietEnd = s.quietEnd;
                  _update(s.copyWith(quietStart: 0, quietEnd: 0));
                }
              },
            ),
            if (s.quietEnabled) ...[
              SettingsRow(
                title: l10n.notifyQuietFrom,
                trailing: _timeChip(p, _hour(context, s.quietStart), true),
                onTap: () async {
                  final h = await _pickHour(s.quietStart);
                  if (h != null && h != s.quietEnd) {
                    _update(_settings!.copyWith(quietStart: h));
                  }
                },
              ),
              SettingsRow(
                title: l10n.notifyQuietTo,
                trailing: _timeChip(p, _hour(context, s.quietEnd), true),
                onTap: () async {
                  final h = await _pickHour(s.quietEnd);
                  if (h != null && h != s.quietStart) {
                    _update(_settings!.copyWith(quietEnd: h));
                  }
                },
              ),
            ],
            SettingsRow(
              icon: Icons.speed_rounded,
              title: l10n.notifyMaxPerDay,
              subtitle: l10n.notifyMaxPerDayDesc,
              trailing: DropdownButton<int>(
                value: s.maxPerDay.clamp(1, 10),
                underline: const SizedBox.shrink(),
                dropdownColor: p.panelTop,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
                iconEnabledColor: p.iconIdle,
                items: [
                  for (final n
                      in {
                          ...const [1, 2, 3, 4, 6, 8, 10],
                          s.maxPerDay.clamp(1, 10),
                        }.toList()
                        ..sort())
                    DropdownMenuItem(value: n, child: Text('$n')),
                ],
                onChanged: (n) {
                  if (n != null && n != s.maxPerDay) {
                    _update(s.copyWith(maxPerDay: n));
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        CtaButton(
          label: l10n.notifySendTest,
          loading: _sendingTest,
          onPressed: _sendTest,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
          child: Text(
            l10n.notifyFootnote,
            style: TextStyle(fontSize: 12.5, height: 1.5, color: p.mutedText),
          ),
        ),
      ],
    );
  }

  Widget _timeChip(AuthPalette p, String text, bool enabled) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.fieldBorderFilled),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: enabled ? p.text : p.mutedText,
        ),
      ),
    );
  }
}
