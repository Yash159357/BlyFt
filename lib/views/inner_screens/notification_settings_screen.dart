import 'package:blyft/controller/services/notification_settings_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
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
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pushNotifications)),
      body: _body(context, l10n),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final s = _settings;
    if (s == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? '', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: Text(l10n.retry)),
            ],
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );

    return ListView(
      children: [
        header(l10n.notifyWhatToSend),
        SwitchListTile(
          secondary: const Icon(Icons.bolt),
          title: Text(l10n.notifyBreaking),
          subtitle: Text(l10n.notifyBreakingDesc),
          value: s.breaking,
          onChanged: (v) => _update(s.copyWith(breaking: v)),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.wb_sunny_outlined),
          title: Text(l10n.notifyDigest),
          subtitle: Text(l10n.notifyDigestDesc),
          value: s.digest,
          onChanged: (v) => _update(s.copyWith(digest: v)),
        ),
        ListTile(
          enabled: s.digest,
          leading: const Icon(Icons.schedule),
          title: Text(l10n.notifyDigestTime),
          trailing: Text(_hour(context, s.digestHour)),
          onTap: () async {
            final h = await _pickHour(s.digestHour);
            if (h != null && h != s.digestHour) {
              _update(_settings!.copyWith(digestHour: h));
            }
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.update),
          title: Text(l10n.notifyStoryUpdates),
          subtitle: Text(l10n.notifyStoryUpdatesDesc),
          value: s.storyUpdates,
          onChanged: (v) => _update(s.copyWith(storyUpdates: v)),
        ),
        header(l10n.notifyWhen),
        SwitchListTile(
          secondary: const Icon(Icons.bedtime_outlined),
          title: Text(l10n.notifyQuietHours),
          subtitle: Text(l10n.notifyQuietHoursDesc),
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
          ListTile(
            contentPadding: const EdgeInsetsDirectional.only(
              start: 72,
              end: 16,
            ),
            title: Text(l10n.notifyQuietFrom),
            trailing: Text(_hour(context, s.quietStart)),
            onTap: () async {
              final h = await _pickHour(s.quietStart);
              if (h != null && h != s.quietEnd) {
                _update(_settings!.copyWith(quietStart: h));
              }
            },
          ),
          ListTile(
            contentPadding: const EdgeInsetsDirectional.only(
              start: 72,
              end: 16,
            ),
            title: Text(l10n.notifyQuietTo),
            trailing: Text(_hour(context, s.quietEnd)),
            onTap: () async {
              final h = await _pickHour(s.quietEnd);
              if (h != null && h != s.quietStart) {
                _update(_settings!.copyWith(quietEnd: h));
              }
            },
          ),
        ],
        ListTile(
          leading: const Icon(Icons.speed),
          title: Text(l10n.notifyMaxPerDay),
          subtitle: Text(l10n.notifyMaxPerDayDesc),
          trailing: DropdownButton<int>(
            value: s.maxPerDay.clamp(1, 10),
            underline: const SizedBox.shrink(),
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
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: _sendingTest ? null : _sendTest,
            icon:
                _sendingTest
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.notifications_outlined),
            label: Text(l10n.notifySendTest),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(l10n.notifyFootnote, style: theme.textTheme.bodySmall),
        ),
      ],
    );
  }
}
