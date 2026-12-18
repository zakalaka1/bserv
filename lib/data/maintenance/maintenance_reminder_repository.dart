import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../app/app_config.dart';
import '../appointments/appointment_repository.dart';

/// The deterministic document id of the reminder for [appointmentId] and
/// [ruleId], so opening the Maintenance screen twice never creates a duplicate.
String maintenanceReminderId(String appointmentId, String ruleId) =>
    '${appointmentId}__$ruleId';

/// One maintenance reminder for a completed appointment.
class MaintenanceReminder {
  const MaintenanceReminder({
    required this.id,
    required this.appointmentId,
    required this.ruleId,
    required this.ruleLabel,
    required this.customerName,
    required this.phone,
    required this.serviceType,
    required this.completedOn,
    required this.dueOn,
    required this.message,
    this.adminNote = '',
    this.stopped = false,
    this.lastAction,
    this.lastActionAt,
  });

  final String id;
  final String appointmentId;
  final String ruleId;

  /// The rule's label at the time the reminder was created, so the screen keeps
  /// reading sensibly even after the rule is renamed or removed.
  final String ruleLabel;
  final String customerName;

  /// The stored `999-999-9999` number the SMS is addressed to.
  final String phone;
  final String serviceType;

  /// The day the appointment was completed; the anchor every recurrence counts
  /// from.
  final DateTime completedOn;

  /// The day this occurrence is due. In the past means the reminder is overdue.
  final DateTime dueOn;

  /// The pre-filled SMS text, editable by the admin.
  final String message;

  /// The admin's comment on the appointment, shown under the SMS text and never
  /// included in it.
  final String adminNote;

  /// Whether the admin stopped the recurrence for this appointment.
  final bool stopped;

  /// The last action the admin took on this occurrence, as the repository
  /// stored it: `sent`, `dismissed` (skipped or rolled forward) or `stopped`.
  final String? lastAction;

  /// When [lastAction] happened. Sending keeps the occurrence on screen, so the
  /// screen reads this to keep the "already sent" card until it rolls forward.
  final DateTime? lastActionAt;

  /// Whether the current occurrence has been sent but not yet rolled forward.
  /// The screen shows this by outlining the Edit button.
  bool get wasSent => lastAction == 'sent';

  factory MaintenanceReminder.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final completedOn =
        (data['completedOn'] as Timestamp?)?.toDate() ?? DateTime(1970);
    return MaintenanceReminder(
      id: document.id,
      appointmentId: data['appointmentId'] as String? ?? '',
      ruleId: data['ruleId'] as String? ?? '',
      ruleLabel: data['ruleLabel'] as String? ?? '',
      customerName: data['customerName'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      serviceType: data['serviceType'] as String? ?? '',
      completedOn: completedOn,
      dueOn: (data['dueOn'] as Timestamp?)?.toDate() ?? completedOn,
      message: data['message'] as String? ?? '',
      adminNote: data['adminNote'] as String? ?? '',
      stopped: data['stopped'] as bool? ?? false,
      lastAction: data['lastAction'] as String?,
      lastActionAt: (data['lastActionAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// The date [reminder] rolls to when the admin sends or skips it: the
/// occurrence strictly after its current [MaintenanceReminder.dueOn].
///
/// Anchoring on the reminder's own due date, not today, is what lets a
/// reminder that is still in the future move forward: anchoring on today would
/// return the very occurrence being skipped. Null when the rule does not
/// repeat, so the reminder should stop instead.
DateTime? nextReminderDueOn(MaintenanceReminder reminder) {
  final rule = MaintenanceCalendar.ruleFor(
    reminder.serviceType,
    reminder.ruleId,
  );
  return rule?.nextDueAfter(
    _dateOnly(reminder.completedOn),
    _dateOnly(reminder.dueOn),
  );
}

/// Whether [reminder] was sent on an earlier day and should now roll forward to
/// its next occurrence, or stop when the rule does not repeat.
///
/// Sending only records the action, so the card stays on screen with its
/// original due date for the rest of that day. This returns true from the first
/// time the screen opens on a later day, and [syncReminders] applies the move
/// then, instead of a scheduled job.
bool sentRolloverDue(MaintenanceReminder reminder, DateTime today) {
  final sentAt = reminder.lastActionAt;
  if (reminder.stopped || !reminder.wasSent || sentAt == null) return false;
  return _dateOnly(sentAt).isBefore(_dateOnly(today));
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Admin-only maintenance reminders for completed services.
abstract interface class MaintenanceReminderRepository {
  /// Every reminder, including stopped ones and occurrences outside the
  /// look-ahead window; the screen decides what to show.
  Stream<List<MaintenanceReminder>> watchReminders();

  /// Creates the reminders that have come due inside the look-ahead window for
  /// completed appointments flagged `reminderEligible`, and nothing else. It
  /// also rolls reminders sent on an earlier day forward, since sending keeps
  /// their card on screen for the rest of the send day.
  ///
  /// The window starts at [today] and reaches [lookAheadDays] into the future,
  /// so a missed occurrence is skipped instead of appearing overdue. Safe to
  /// call every time the screen opens: an existing reminder is never rewritten.
  Future<void> syncReminders({
    required DateTime today,
    required int lookAheadDays,
  });

  /// Saves the admin's edited SMS text for [reminderId].
  Future<void> updateMessage(String reminderId, String message);

  /// Records that the reminder was sent without moving its due date, so the same
  /// card stays on screen for the rest of the day. It rolls forward to its next
  /// occurrence (or stops, when the rule does not repeat) on the next day the
  /// screen opens, through [syncReminders].
  Future<void> markSent(String reminderId);

  /// Skips the current occurrence and rolls the reminder forward. A one-time
  /// reminder is stopped instead.
  Future<void> skip(String reminderId);

  /// Ends the recurrence for this reminder.
  Future<void> stop(String reminderId);
}

class FirebaseMaintenanceReminderRepository
    implements MaintenanceReminderRepository {
  FirebaseMaintenanceReminderRepository(this._firestore, this._auth);

  static const _collection = 'maintenanceReminders';
  static const _maxMessageLength = 1000;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _reminders =>
      _firestore.collection(_collection);

  @override
  Stream<List<MaintenanceReminder>> watchReminders() {
    return _reminders.snapshots().map((snapshot) {
      final reminders = [
        for (final document in snapshot.docs)
          MaintenanceReminder.fromDocument(document),
      ];
      reminders.sort((a, b) => a.dueOn.compareTo(b.dueOn));
      return reminders;
    });
  }

  @override
  Future<void> syncReminders({
    required DateTime today,
    required int lookAheadDays,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'An admin user must be signed in to load maintenance reminders.',
      );
    }

    final day = _dateOnly(today);
    final windowEnd = _addDays(day, lookAheadDays);
    final existing = await _reminders.get();
    final knownIds = {for (final document in existing.docs) document.id};

    final batch = _firestore.batch();
    var writes = 0;

    // A reminder sent on an earlier day keeps its card until now: roll it to its
    // next occurrence, or stop it when the rule does not repeat.
    for (final document in existing.docs) {
      final reminder = MaintenanceReminder.fromDocument(document);
      if (!sentRolloverDue(reminder, day)) continue;
      final next = nextReminderDueOn(reminder);
      if (next == null) {
        batch.update(document.reference, {'stopped': true});
      } else {
        batch.update(document.reference, {
          'dueOn': Timestamp.fromDate(next),
          // Clear the send marker so the refreshed card is not shown as sent;
          // rolling forward is not another send.
          'lastAction': 'dismissed',
          'lastActionAt': FieldValue.serverTimestamp(),
        });
      }
      writes++;
    }

    final appointments = await _firestore
        .collection('appointments')
        .where('status', isEqualTo: 'completed')
        .get();
    for (final document in appointments.docs) {
      final appointment = AppointmentRecord.fromDocument(document);
      // Only a completed visit whose bell is on opts into the maintenance
      // calendar; a routine completion never creates reminders.
      if (!appointment.reminderEligible) continue;
      final completedOn = _dateOnly(appointment.appointmentDate);
      for (final rule in MaintenanceCalendar.rulesFor(
        appointment.serviceType,
      )) {
        final id = maintenanceReminderId(appointment.id, rule.id);
        if (knownIds.contains(id)) continue;
        final dueOn = rule.firstDueOnOrAfter(completedOn, day);
        if (dueOn == null || dueOn.isAfter(windowEnd)) continue;

        batch.set(_reminders.doc(id), {
          'appointmentId': appointment.id,
          'ruleId': rule.id,
          'ruleLabel': rule.label,
          'customerName': appointment.customerName,
          'phone': appointment.phone,
          'serviceType': appointment.serviceType,
          'completedOn': Timestamp.fromDate(completedOn),
          'dueOn': Timestamp.fromDate(dueOn),
          'message': rule.messageFor(appointment.customerName),
          'adminNote': appointment.adminNote,
          'stopped': false,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': user.uid,
        });
        writes++;
      }
    }
    if (writes == 0) return;
    await batch.commit();
  }

  @override
  Future<void> updateMessage(String reminderId, String message) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('The maintenance message cannot be empty.');
    }
    if (trimmed.length > _maxMessageLength) {
      throw ArgumentError('The maintenance message is too long.');
    }
    await _reminders.doc(reminderId).update({'message': trimmed});
  }

  @override
  Future<void> markSent(String reminderId) async {
    // Record the send but leave the due date alone, so the card stays on screen
    // with its original date. syncReminders rolls it forward on a later day.
    await _reminders.doc(reminderId).update({
      'lastAction': 'sent',
      'lastActionAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> skip(String reminderId) => _advance(reminderId);

  @override
  Future<void> stop(String reminderId) async {
    await _reminders.doc(reminderId).update({
      'stopped': true,
      'lastAction': 'stopped',
      'lastActionAt': FieldValue.serverTimestamp(),
    });
  }

  /// Skips the current occurrence: moves [reminderId] to its next occurrence, or
  /// stops it when the rule does not repeat.
  Future<void> _advance(String reminderId) async {
    final reference = _reminders.doc(reminderId);
    final snapshot = await reference.get();
    if (!snapshot.exists) return;

    final reminder = MaintenanceReminder.fromDocument(snapshot);
    final next = nextReminderDueOn(reminder);

    await reference.update({
      if (next != null) 'dueOn': Timestamp.fromDate(next),
      'stopped': next == null,
      'lastAction': 'dismissed',
      'lastActionAt': FieldValue.serverTimestamp(),
    });
  }

  DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);
}
