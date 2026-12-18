import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_config.dart';
import '../../data/maintenance/maintenance_reminder_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../services/maintenance_sms.dart';

/// Admin-only maintenance calendar for completed services.
///
/// Opening the screen generates the reminders that have come due inside
/// [MaintenanceCalendar.lookAheadDays]; from then on the list follows Firestore.
/// Each card can edit the message the SMS will carry, send the pre-filled SMS,
/// skip the current occurrence, or stop the recurrence. Sending keeps the card
/// in place with its due date; opening the screen on a later day rolls it
/// forward to its next occurrence.
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key, required this.repository});

  final MaintenanceReminderRepository repository;

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  late final Stream<List<MaintenanceReminder>> _reminders;

  /// Reminders whose action is in flight, so a second tap cannot send twice.
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _reminders = widget.repository.watchReminders();
    unawaited(_generateReminders());
  }

  /// Creates this window's reminders the first time the admin opens the screen.
  /// Failures only cost the generation, never the reminders already stored.
  Future<void> _generateReminders() async {
    try {
      await widget.repository.syncReminders(
        today: DateUtils.dateOnly(DateTime.now()),
        lookAheadDays: MaintenanceCalendar.lookAheadDays,
      );
    } catch (error, stackTrace) {
      // Generation is best-effort: the stored reminders still stream in. Log the
      // real failure (usually a missing Firestore rule or an offline device) and
      // keep the message distinct from a load failure.
      debugPrint('Maintenance reminder generation failed: $error\n$stackTrace');
      if (!mounted) return;
      _showMessage(AppLocalizations.of(context)!.maintenanceGenerateFailed);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs [action] with the card's buttons disabled and reports a failure
  /// without losing the reminder.
  Future<bool> _run(
    MaintenanceReminder reminder,
    Future<void> Function() action, {
    required String failure,
  }) async {
    if (_busyIds.contains(reminder.id)) return false;
    setState(() => _busyIds.add(reminder.id));
    try {
      await action();
      return true;
    } catch (_) {
      if (mounted) _showMessage(failure);
      return false;
    } finally {
      if (mounted) setState(() => _busyIds.remove(reminder.id));
    }
  }

  Future<void> _sendSms(
    AppLocalizations localizations,
    MaintenanceReminder reminder,
  ) async {
    final uri = maintenanceSmsUri(
      phone: reminder.phone,
      message: reminder.message,
    );
    if (uri == null) {
      _showMessage(localizations.maintenanceSmsUnavailable);
      return;
    }
    final opened = await openSmsApp(uri);
    if (!mounted) return;
    if (!opened) {
      _showMessage(localizations.maintenanceSmsUnavailable);
      return;
    }
    final marked = await _run(
      reminder,
      () => widget.repository.markSent(reminder.id),
      failure: localizations.maintenanceActionFailed,
    );
    if (marked && mounted) _showMessage(localizations.maintenanceSmsOpened);
  }

  Future<void> _skip(
    AppLocalizations localizations,
    MaintenanceReminder reminder,
  ) async {
    final skipped = await _run(
      reminder,
      () => widget.repository.skip(reminder.id),
      failure: localizations.maintenanceActionFailed,
    );
    if (skipped && mounted) _showMessage(localizations.maintenanceSkipped);
  }

  Future<void> _stop(
    AppLocalizations localizations,
    MaintenanceReminder reminder,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(localizations.maintenanceStop),
        content: Text(localizations.maintenanceStopPrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(localizations.cancel),
          ),
          FilledButton(
            key: const ValueKey('confirm-stop-maintenance'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(localizations.maintenanceStop),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final stopped = await _run(
      reminder,
      () => widget.repository.stop(reminder.id),
      failure: localizations.maintenanceActionFailed,
    );
    if (stopped && mounted) _showMessage(localizations.maintenanceStopped);
  }

  Future<void> _editMessage(
    AppLocalizations localizations,
    MaintenanceReminder reminder,
  ) async {
    var draft = reminder.message;
    final edited = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(localizations.maintenanceEditMessage),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (reminder.adminNote.isNotEmpty) ...[
              Text(
                reminder.adminNote,
                key: const ValueKey('maintenance-edit-admin-note'),
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              key: const ValueKey('maintenance-message-field'),
              initialValue: reminder.message,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              maxLength: 1000,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: localizations.maintenanceMessage,
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
              onChanged: (value) => draft = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(localizations.cancel),
          ),
          FilledButton(
            key: const ValueKey('save-maintenance-message'),
            onPressed: () => Navigator.of(dialogContext).pop(draft),
            child: Text(localizations.save),
          ),
        ],
      ),
    );
    if (edited == null || !mounted) return;
    if (edited.trim().isEmpty) {
      _showMessage(localizations.contentRequired);
      return;
    }

    final saved = await _run(
      reminder,
      () => widget.repository.updateMessage(reminder.id, edited),
      failure: localizations.maintenanceActionFailed,
    );
    if (saved && mounted) _showMessage(localizations.maintenanceMessageSaved);
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final today = DateUtils.dateOnly(DateTime.now());
    final windowEnd = DateUtils.addDaysToDate(
      today,
      MaintenanceCalendar.lookAheadDays,
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: StreamBuilder<List<MaintenanceReminder>>(
          stream: _reminders,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _centeredMessage(localizations.maintenanceLoadFailed);
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            // Stopped reminders and occurrences beyond the look-ahead window
            // stay stored but drop off the list, so it stays short.
            final reminders =
                (snapshot.data ?? const <MaintenanceReminder>[])
                    .where(
                      (reminder) =>
                          !reminder.stopped &&
                          !reminder.dueOn.isAfter(windowEnd),
                    )
                    .toList()
                  ..sort((a, b) => a.dueOn.compareTo(b.dueOn));
            if (reminders.isEmpty) {
              return _centeredMessage(
                localizations.maintenanceEmpty(
                  MaintenanceCalendar.lookAheadDays,
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: reminders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) =>
                  _buildCard(context, localizations, reminders[index], today),
            );
          },
        ),
      ),
    );
  }

  Widget _centeredMessage(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    AppLocalizations localizations,
    MaintenanceReminder reminder,
    DateTime today,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isOverdue = reminder.dueOn.isBefore(today);
    final isBusy = _busyIds.contains(reminder.id);
    // A reminder that was already sent stays on screen with its Edit button
    // outlined until it rolls forward on a later day.
    final wasSent = reminder.wasSent;
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(reminder.dueOn);
    final dateLabel = isOverdue
        ? localizations.maintenanceOverdueSince(date)
        : localizations.maintenanceDueOn(date);

    return Card(
      key: ValueKey('maintenance-reminder-${reminder.id}'),
      margin: EdgeInsets.zero,
      color: isOverdue
          ? colorScheme.errorContainer
          : colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    reminder.ruleLabel,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (isOverdue)
                  Chip(
                    key: ValueKey('maintenance-overdue-${reminder.id}'),
                    label: Text(localizations.maintenanceOverdue),
                    backgroundColor: colorScheme.error,
                    labelStyle: TextStyle(color: colorScheme.onError),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              localizations.maintenanceForCustomer(
                reminder.customerName,
                reminder.phone,
              ),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              dateLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: isOverdue
                    ? colorScheme.onErrorContainer
                    : colorScheme.onSurfaceVariant,
                fontWeight: isOverdue ? FontWeight.w600 : null,
              ),
            ),
            const SizedBox(height: 12),
            Text(reminder.message, style: theme.textTheme.bodyMedium),
            if (reminder.adminNote.isNotEmpty) ...[
              const Divider(),
              Text(
                reminder.adminNote,
                key: ValueKey('maintenance-admin-note-${reminder.id}'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                wasSent
                    ? OutlinedButton.icon(
                        key: ValueKey('maintenance-edit-${reminder.id}'),
                        onPressed: isBusy
                            ? null
                            : () => _editMessage(localizations, reminder),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(localizations.edit),
                      )
                    : FilledButton.icon(
                        key: ValueKey('maintenance-edit-${reminder.id}'),
                        onPressed: isBusy
                            ? null
                            : () => _editMessage(localizations, reminder),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(localizations.edit),
                      ),
                OutlinedButton.icon(
                  key: ValueKey('maintenance-send-${reminder.id}'),
                  onPressed: isBusy
                      ? null
                      : () => _sendSms(localizations, reminder),
                  icon: const Icon(Icons.sms_outlined),
                  label: Text(localizations.maintenanceSendSms),
                ),
                TextButton(
                  key: ValueKey('maintenance-skip-${reminder.id}'),
                  onPressed: isBusy
                      ? null
                      : () => _skip(localizations, reminder),
                  child: Text(localizations.maintenanceSkip),
                ),
                TextButton(
                  key: ValueKey('maintenance-stop-${reminder.id}'),
                  onPressed: isBusy
                      ? null
                      : () => _stop(localizations, reminder),
                  child: Text(localizations.maintenanceStop),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
