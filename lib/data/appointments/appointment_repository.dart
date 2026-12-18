import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/app_config.dart';
import '../blocked_phones/blocked_phone_repository.dart';

class AppointmentDraft {
  const AppointmentDraft({
    required this.appointmentDate,
    required this.timeSlot,
    required this.customerName,
    required this.phone,
    required this.streetAddress,
    required this.city,
    required this.postalCode,
    required this.issueDescription,
    required this.serviceType,
    this.photo,
  });

  final DateTime appointmentDate;
  final String timeSlot;
  final String customerName;
  final String phone;
  final String streetAddress;
  final String city;
  final String postalCode;
  final String issueDescription;

  /// What the customer booked, for example `maintain heat`.
  final String serviceType;
  final XFile? photo;
}

/// Normalizes a phone number to `999-999-9999` for storage.
///
/// The form accepts `9999999999`, `999-999-9999`, and `999-9999999`; every one
/// of those becomes `999-999-9999`. Input that does not carry 10 digits is
/// returned trimmed so nothing is silently lost. Applying this twice is safe.
String formatPhoneNumber(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 10) {
    return '${digits.substring(0, 3)}-${digits.substring(3, 6)}-'
        '${digits.substring(6)}';
  }
  return input.trim();
}

/// The phone formats the booking form and the inline editor accept: ten
/// digits, `999-999-9999`, or `999-9999999`.
final _acceptedPhoneFormats = RegExp(
  r'^(?:\d{10}|\d{3}-\d{3}-\d{4}|\d{3}-\d{7})$',
);

/// Whether [input] is a phone number in one of the [_acceptedPhoneFormats],
/// ignoring surrounding whitespace.
///
/// An empty value is not a number; callers report that separately, because the
/// booking form calls it "required" while the inline editor just refuses it.
bool isValidPhoneNumber(String input) =>
    _acceptedPhoneFormats.hasMatch(input.trim());

/// Normalizes a postal code to `A9A 9A9` for storage (uppercase, one space
/// after the third character). Accepts `A9A9A9` and `A9A 9A9`, any case.
/// Input without six alphanumerics is returned trimmed and uppercased. Applying
/// this twice is safe.
String formatPostalCode(String input) {
  final characters = input
      .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
      .toUpperCase();
  if (characters.length == 6) {
    return '${characters.substring(0, 3)} ${characters.substring(3)}';
  }
  return input.trim().toUpperCase();
}

/// Thrown by `createAppointment` when the customer has reached one of the
/// configured [BookingLimits].
class BookingLimitExceededException implements Exception {
  const BookingLimitExceededException(this.limit);

  /// Which cap the customer has reached.
  final BookingLimit limit;

  /// The configured maximum for [limit], so the UI can explain the refusal.
  int get allowed => switch (limit) {
    BookingLimit.scheduledAppointments =>
      BookingLimits.maxScheduledAppointments,
    BookingLimit.appointmentsPerYear => BookingLimits.maxAppointmentsPerYear,
  };

  @override
  String toString() =>
      'BookingLimitExceededException(${limit.name}, allowed: $allowed)';
}

/// Thrown by the booking flow when the customer's phone number is on the
/// admin-managed block list, so no appointment can be created for it.
///
/// The UI deliberately shows a generic message for this refusal: it must not
/// reveal that the number is blocked.
class BlockedPhoneException implements Exception {
  const BlockedPhoneException();

  @override
  String toString() => 'BlockedPhoneException()';
}

/// Counts the appointments that count towards [BookingLimits]: how many are
/// still `scheduled`, and how many are dated in [year] in any status.
///
/// Kept separate from Firestore so the counting rule can be unit tested.
({int scheduledCount, int appointmentsThisYear}) countAppointmentsTowardsLimits(
  Iterable<({String status, DateTime? appointmentDate})> appointments, {
  required int year,
}) {
  var scheduledCount = 0;
  var appointmentsThisYear = 0;
  for (final appointment in appointments) {
    if (appointment.status == 'scheduled') scheduledCount++;
    final date = appointment.appointmentDate;
    if (date != null && date.year == year) appointmentsThisYear++;
  }
  return (
    scheduledCount: scheduledCount,
    appointmentsThisYear: appointmentsThisYear,
  );
}

/// Chooses the appointment to show on the customer's Next tab.
///
/// Prefers the soonest `scheduled` appointment dated on or after [today]. With
/// nothing upcoming, it falls back to the most recently dated appointment in
/// any status, so a customer with only past bookings still sees one.
///
/// [today] must be date-only; time components are ignored on both sides.
AppointmentRecord? nextAppointmentFrom(
  Iterable<AppointmentRecord> appointments, {
  required DateTime today,
}) {
  DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  final records = appointments.toList();
  if (records.isEmpty) return null;

  final day = dateOnly(today);
  final upcoming =
      records
          .where(
            (appointment) =>
                appointment.status == 'scheduled' &&
                !dateOnly(appointment.appointmentDate).isBefore(day),
          )
          .toList()
        ..sort((a, b) {
          final byDate = dateOnly(a.appointmentDate)
              .compareTo(dateOnly(b.appointmentDate));
          if (byDate != 0) return byDate;
          return a.createdAt.compareTo(b.createdAt);
        });
  if (upcoming.isNotEmpty) return upcoming.first;

  records.sort((a, b) {
    final byDate = dateOnly(b.appointmentDate)
        .compareTo(dateOnly(a.appointmentDate));
    if (byDate != 0) return byDate;
    return b.createdAt.compareTo(a.createdAt);
  });
  return records.first;
}

/// Matches the time a slot label starts at, for example the `9 am` in
/// `9 am - 11 am`.
final _slotStartPattern = RegExp(
  r'(\d{1,2})(?::(\d{2}))?\s*([ap])\.?\s*m',
  caseSensitive: false,
);

/// The minute of the day a [timeSlot] label starts at, so slots can be ordered
/// within one appointment date.
///
/// Labels such as `9 am - 11 am` and `1:30 pm - 3 pm` are stored as the
/// customer saw them, so the start time is read back out of the text. A label
/// without a recognisable `<hour> am/pm` time - an empty legacy value, or one
/// written in a language this pattern cannot read - returns -1, which makes it
/// sort after every timed slot once the order is reversed.
int _slotStartMinutes(String timeSlot) {
  final match = _slotStartPattern.firstMatch(timeSlot);
  if (match == null) return -1;

  var hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2) ?? '0');
  if (hour < 1 || hour > 12 || minute > 59) return -1;

  if (hour == 12) hour = 0;
  if (match.group(3)!.toLowerCase() == 'p') hour += 12;
  return hour * 60 + minute;
}

/// Chooses the customer's past appointments for the history list on the Next
/// tab.
///
/// Returns appointments dated strictly before [today] and no older than three
/// years, newest first so the earliest ends up at the bottom of the list.
/// Appointments sharing a date are ordered by time slot, latest first, so the
/// history reads back from the end of the day; [AppointmentRecord.createdAt]
/// breaks any remaining tie. Time-of-day components of the date are ignored,
/// matching [nextAppointmentFrom].
List<AppointmentRecord> pastAppointmentsFrom(
  Iterable<AppointmentRecord> appointments, {
  required DateTime today,
}) {
  DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  final day = dateOnly(today);
  final oldest = DateTime(day.year - 3, day.month, day.day);

  final records = appointments.where((appointment) {
    final date = dateOnly(appointment.appointmentDate);
    return date.isBefore(day) && !date.isBefore(oldest);
  }).toList();
  records.sort((a, b) {
    final byDate = dateOnly(b.appointmentDate)
        .compareTo(dateOnly(a.appointmentDate));
    if (byDate != 0) return byDate;
    final bySlot = _slotStartMinutes(b.timeSlot)
        .compareTo(_slotStartMinutes(a.timeSlot));
    if (bySlot != 0) return bySlot;
    return b.createdAt.compareTo(a.createdAt);
  });
  return records;
}

/// The oldest appointment date the no-show sweep still treats as current:
/// [today] minus [expiryDays] days, at midnight.
///
/// An appointment dated on or before this day, while still `scheduled`, is
/// considered abandoned and becomes `cancelled`; see [expiredAppointmentsFrom].
DateTime expiredAppointmentCutoff(DateTime today, {int expiryDays = 2}) =>
    DateTime(today.year, today.month, today.day - expiryDays);

/// The `scheduled` appointments from [appointments] left untouched for at least
/// [expiryDays] days past their appointment date.
///
/// These are the records the lazy no-show sweep cancels: nothing changed their
/// status inside the window, so they count as abandoned. Time-of-day components
/// are ignored, matching [nextAppointmentFrom], and only `scheduled` records
/// qualify - completed, cancelled, and blocked-off entries are already settled.
List<AppointmentRecord> expiredAppointmentsFrom(
  Iterable<AppointmentRecord> appointments, {
  required DateTime today,
  int expiryDays = 2,
}) {
  DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  final cutoff = expiredAppointmentCutoff(today, expiryDays: expiryDays);
  return [
    for (final appointment in appointments)
      if (appointment.status == 'scheduled' &&
          !dateOnly(appointment.appointmentDate).isAfter(cutoff))
        appointment,
  ];
}

class AppointmentRecord {
  const AppointmentRecord({
    required this.id,
    required this.appointmentDate,
    required this.timeSlot,
    required this.customerName,
    required this.phone,
    required this.streetAddress,
    required this.city,
    required this.postalCode,
    required this.issueDescription,
    required this.status,
    required this.createdAt,
    this.photoPath,
    this.adminNote = '',
    this.serviceType = '',
    this.reminderEligible = false,
  });

  final String id;
  final DateTime appointmentDate;
  final String timeSlot;
  final String customerName;
  final String phone;
  final String streetAddress;
  final String city;
  final String postalCode;
  final String issueDescription;
  final String status;
  final DateTime createdAt;
  final String? photoPath;

  /// Admin-only free-text note about this booking; blank when none was saved.
  final String adminNote;

  /// The booked service, for example `maintain heat`; blank for older records.
  final String serviceType;

  /// Whether the completed visit feeds the maintenance calendar. The admin
  /// turns it on from the Review screen's bell; leaving `completed` clears it.
  /// Absent on older records, which reads false.
  final bool reminderEligible;

  factory AppointmentRecord.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return AppointmentRecord(
      id: document.id,
      appointmentDate: (data['appointmentDate'] as Timestamp).toDate(),
      timeSlot: data['timeSlot'] as String? ?? '',
      customerName: data['customerName'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      streetAddress: data['streetAddress'] as String? ?? '',
      city: data['city'] as String? ?? '',
      postalCode: data['postalCode'] as String? ?? '',
      issueDescription: data['issueDescription'] as String? ?? '',
      status: data['status'] as String? ?? 'scheduled',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime(1970),
      photoPath: data['photoPath'] as String?,
      adminNote: data['adminNote'] as String? ?? '',
      serviceType: data['serviceType'] as String? ?? '',
      reminderEligible: data['reminderEligible'] as bool? ?? false,
    );
  }
}

/// One blocked-off time slot, stored as an appointment with status `blockedoff`.
class BlockedOffTime {
  const BlockedOffTime({
    required this.id,
    required this.date,
    required this.timeSlot,
    this.adminNote = '',
  });

  /// The backing `blockedoff` document, which also keys the slot's admin note.
  final String id;

  final DateTime date;
  final String timeSlot;

  /// Admin-only free-text note about the hold; blank when none was saved.
  final String adminNote;
}

/// A date and time slot that is no longer bookable (booked or blocked off).
class BookedSlot {
  const BookedSlot({required this.date, required this.timeSlot});

  final DateTime date;
  final String timeSlot;
}

abstract interface class AppointmentRepository {
  Future<void> createAppointment(AppointmentDraft draft);

  /// The customer's next upcoming appointment, or the most recently dated one
  /// when nothing is scheduled today or later (see [nextAppointmentFrom]).
  Stream<AppointmentRecord?> watchNextAppointment();

  /// The customer's past appointments (strictly before today, within three
  /// years), newest first and, within a day, latest time slot first; see
  /// [pastAppointmentsFrom].
  Stream<List<AppointmentRecord>> watchPastAppointments();

  /// Upcoming unavailable slots; safe for any signed-in user (no personal data).
  Stream<List<BookedSlot>> watchBookedSlots();

  Stream<List<BlockedOffTime>> watchBlockedOffTimes();

  /// Blocks and unblocks slots of [date] in one atomic write (admin only).
  Future<void> updateBlockedOffTimes(
    DateTime date, {
    required Set<String> block,
    required Set<String> unblock,
  });

  /// Every customer appointment on [date]; blocked-off entries are excluded.
  Stream<List<AppointmentRecord>> watchAppointmentsByDate(DateTime date);

  /// A download URL for a stored appointment photo, or null if unavailable.
  Future<String?> appointmentPhotoUrl(String photoPath);

  /// Marks [appointment] `completed` or `cancelled` (admin only), keeping the
  /// slot's availability in step with the new status.
  ///
  /// A cancellation frees the slot so another customer can book it; completing
  /// the visit keeps the slot held, and moving back to `scheduled` takes it
  /// again. Leaving `completed` also clears the maintenance-reminder flag, so a
  /// visit that is completed again starts with reminders off.
  Future<void> updateAppointmentStatus(
    AppointmentRecord appointment,
    String status,
  );

  /// Turns maintenance reminders on or off for a completed appointment (admin
  /// only), without changing its status.
  Future<void> setReminderEligible(String appointmentId, bool eligible);

  /// Cancels [appointment] and leaves its slot held by a `blockedoff`
  /// placeholder, so the time stays unbookable (admin only).
  ///
  /// This is the admin's "do not use this time" action. Unlike a plain
  /// cancellation the slot is not offered to anyone else, and the Block off
  /// screen shows it as already checked.
  Future<void> blockOffAppointment(AppointmentRecord appointment);

  /// Stores the admin's free-text note on [appointmentId]; an empty [note]
  /// clears it.
  Future<void> updateAppointmentNote(String appointmentId, String note);

  /// Stores a corrected service type on [appointmentId] (admin only).
  ///
  /// [serviceType] is the catalog's `storageValue`, for example
  /// `furnace install`. The maintenance calendar reads the stored value when it
  /// generates reminders, so a correction changes which reminders a completed
  /// visit produces.
  Future<void> updateAppointmentServiceType(
    String appointmentId,
    String serviceType,
  );

  /// Cancels the signed-in customer's own appointment and frees its time slot
  /// so another customer can book it.
  Future<void> cancelAppointment(AppointmentRecord appointment);

  /// Cancels every `scheduled` appointment that has sat untouched for at least
  /// [expiryDays] days past its date, freeing each released slot (admin only).
  ///
  /// This is the lazy no-show sweep the Review screen runs when it opens, so
  /// abandoned bookings never linger as `scheduled`. Already-settled records are
  /// skipped, so repeated calls are harmless. Returns how many were cancelled.
  Future<int> cancelExpiredAppointments({
    required DateTime today,
    int expiryDays = 2,
  });

  /// Edits the signed-in customer's own appointment, changing only the fields
  /// that are provided. A [phone] is normalized to `999-999-9999` and stored
  /// with its digits; the rules refuse a number on the block list. A [photo] is
  /// uploaded and stored as an attachment; the booking rules allow adding a
  /// photo only when none is stored yet.
  Future<void> updateOwnAppointment(
    String appointmentId, {
    String? customerName,
    String? issueDescription,
    String? phone,
    XFile? photo,
  });
}

class FirebaseAppointmentRepository implements AppointmentRepository {
  FirebaseAppointmentRepository(this._firestore, this._storage, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;

  @override
  Future<void> createAppointment(AppointmentDraft draft) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated user is required to book.');
    }

    await _ensureWithinBookingLimits(user);

    final appointment = _firestore.collection('appointments').doc();
    String? photoPath;

    try {
      final photo = draft.photo;
      if (photo != null) {
        final reference = _storage
            .ref('appointment-photos/${user.uid}/${appointment.id}')
            .child(_safeFileName(photo.name));
        final Uint8List bytes = await photo.readAsBytes();
        await reference.putData(
          bytes,
          SettableMetadata(contentType: _contentType(photo.name)),
        );
        photoPath = reference.fullPath;
      }

      final day = _dateOnly(draft.appointmentDate);
      final batch = _firestore.batch();
      batch.set(appointment, {
        'appointmentDate': Timestamp.fromDate(day),
        'timeSlot': draft.timeSlot,
        'customerName': draft.customerName.trim(),
        'phone': formatPhoneNumber(draft.phone),
        'phoneDigits': phoneDigits(draft.phone),
        'streetAddress': draft.streetAddress.trim(),
        'city': draft.city.trim(),
        'postalCode': formatPostalCode(draft.postalCode),
        'issueDescription': draft.issueDescription.trim(),
        'serviceType': draft.serviceType.trim(),
        'userId': user.uid,
        'userEmail': ?user.email,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'scheduled',
        'photoPath': ?photoPath,
      });
      // Fails if another user already took this slot (document exists).
      batch.set(
        _firestore.collection('bookedSlots').doc(_slotId(day, draft.timeSlot)),
        {
          'appointmentDate': Timestamp.fromDate(day),
          'timeSlot': draft.timeSlot,
          'appointmentId': appointment.id,
        },
      );
      await batch.commit();
    } catch (_) {
      if (photoPath != null) {
        try {
          await _storage.ref(photoPath).delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Stream<AppointmentRecord?> watchNextAppointment() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(null);

    return _firestore
        .collection('appointments')
        .where('userId', isEqualTo: user.uid)
        .snapshots()
        .map(
          (snapshot) => nextAppointmentFrom(
            snapshot.docs.map(AppointmentRecord.fromDocument),
            today: _dateOnly(DateTime.now()),
          ),
        );
  }

  @override
  Stream<List<AppointmentRecord>> watchPastAppointments() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(const []);

    return _firestore
        .collection('appointments')
        .where('userId', isEqualTo: user.uid)
        .snapshots()
        .map(
          (snapshot) => pastAppointmentsFrom(
            snapshot.docs.map(AppointmentRecord.fromDocument),
            today: _dateOnly(DateTime.now()),
          ),
        );
  }

  @override
  Stream<List<BookedSlot>> watchBookedSlots() {
    return _firestore
        .collection('bookedSlots')
        .where(
          'appointmentDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(_dateOnly(DateTime.now())),
        )
        .snapshots()
        .map(
          (snapshot) => [
            for (final document in snapshot.docs)
              BookedSlot(
                date: _dateOnly(
                  (document.data()['appointmentDate'] as Timestamp).toDate(),
                ),
                timeSlot: document.data()['timeSlot'] as String? ?? '',
              ),
          ],
        );
  }

  @override
  Stream<List<BlockedOffTime>> watchBlockedOffTimes() {
    return _firestore
        .collection('appointments')
        .where('status', isEqualTo: 'blockedoff')
        .snapshots()
        .map(
          (snapshot) => [
            for (final document in snapshot.docs)
              BlockedOffTime(
                id: document.id,
                date: _dateOnly(
                  (document.data()['appointmentDate'] as Timestamp).toDate(),
                ),
                timeSlot: document.data()['timeSlot'] as String? ?? '',
                adminNote: document.data()['adminNote'] as String? ?? '',
              ),
          ],
        );
  }

  @override
  Future<void> updateBlockedOffTimes(
    DateTime date, {
    required Set<String> block,
    required Set<String> unblock,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin user is required.');
    }

    final day = DateTime(date.year, date.month, date.day);
    final batch = _firestore.batch();
    for (final slot in block) {
      final id = _slotId(day, slot);
      batch.set(_firestore.collection('appointments').doc(id), {
        'appointmentDate': Timestamp.fromDate(day),
        'timeSlot': slot,
        'status': 'blockedoff',
        'createdBy': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_firestore.collection('bookedSlots').doc(id), {
        'appointmentDate': Timestamp.fromDate(day),
        'timeSlot': slot,
        'appointmentId': id,
      });
    }
    for (final slot in unblock) {
      final id = _slotId(day, slot);
      batch.delete(_firestore.collection('appointments').doc(id));
      batch.delete(_firestore.collection('bookedSlots').doc(id));
    }
    await batch.commit();
  }

  @override
  Stream<List<AppointmentRecord>> watchAppointmentsByDate(DateTime date) {
    // A single equality filter keeps this on the automatic single-field index;
    // blocked-off entries are dropped in Dart because they are not bookings.
    return _firestore
        .collection('appointments')
        .where(
          'appointmentDate',
          isEqualTo: Timestamp.fromDate(_dateOnly(date)),
        )
        .snapshots()
        .map(
          (snapshot) => [
            for (final document in snapshot.docs)
              if (document.data()['status'] != 'blockedoff')
                AppointmentRecord.fromDocument(document),
          ],
        );
  }

  @override
  Future<String?> appointmentPhotoUrl(String photoPath) async {
    try {
      return await _storage.ref(photoPath).getDownloadURL();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> updateAppointmentStatus(
    AppointmentRecord appointment,
    String status,
  ) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin user is required.');
    }

    final day = _dateOnly(appointment.appointmentDate);
    final slot = _firestore
        .collection('bookedSlots')
        .doc(_slotId(day, appointment.timeSlot));
    final batch = _firestore.batch();
    batch.update(_firestore.collection('appointments').doc(appointment.id), {
      'status': status,
      // Leaving `completed` clears the reminder flag, so a visit that is
      // completed again always starts with maintenance reminders off.
      if (status != 'completed') 'reminderEligible': false,
    });
    if (status == 'cancelled') {
      // Cancelling hands the time back, so another customer can book it.
      batch.delete(slot);
    } else if (appointment.status == 'cancelled') {
      // Reviving a cancellation takes the time again. The write only succeeds
      // as a create, so it fails rather than overwrite a slot that somebody
      // else booked meanwhile.
      batch.set(slot, {
        'appointmentDate': Timestamp.fromDate(day),
        'timeSlot': appointment.timeSlot,
        'appointmentId': appointment.id,
      });
    }
    await batch.commit();
  }

  @override
  Future<void> setReminderEligible(String appointmentId, bool eligible) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin user is required.');
    }

    // The flag sits in its own write so toggling it never disturbs the status
    // or the slot's availability.
    await _firestore.collection('appointments').doc(appointmentId).update({
      'reminderEligible': eligible,
    });
  }

  @override
  Future<void> blockOffAppointment(AppointmentRecord appointment) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin user is required.');
    }

    final day = _dateOnly(appointment.appointmentDate);
    final slotId = _slotId(day, appointment.timeSlot);
    final batch = _firestore.batch();
    batch.update(_firestore.collection('appointments').doc(appointment.id), {
      'status': 'cancelled',
    });
    // The placeholder keeps the slot unbookable and uses the same
    // deterministic id as `updateBlockedOffTimes`, so the Block off screen
    // shows this slot as already checked. The slot's own `bookedSlots` guard is
    // left in place and keeps holding the time.
    batch.set(_firestore.collection('appointments').doc(slotId), {
      'appointmentDate': Timestamp.fromDate(day),
      'timeSlot': appointment.timeSlot,
      'status': 'blockedoff',
      'createdBy': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  @override
  Future<void> updateAppointmentNote(String appointmentId, String note) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin user is required.');
    }

    // An empty string keeps the field always present, which keeps the
    // Firestore rule simple and lets the admin clear a note.
    await _firestore.collection('appointments').doc(appointmentId).update({
      'adminNote': note.trim(),
    });
  }

  @override
  Future<void> updateAppointmentServiceType(
    String appointmentId,
    String serviceType,
  ) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin user is required.');
    }

    // The service type sits in its own rule so the write only touches this
    // field; the booking and its availability index stay as they are.
    await _firestore.collection('appointments').doc(appointmentId).update({
      'serviceType': serviceType.trim(),
    });
  }

  @override
  Future<void> cancelAppointment(AppointmentRecord appointment) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated user is required to cancel.');
    }

    final day = _dateOnly(appointment.appointmentDate);
    final batch = _firestore.batch();
    batch.update(_firestore.collection('appointments').doc(appointment.id), {
      'status': 'cancelled',
    });
    // Releasing the slot lets another customer book the same time.
    batch.delete(
      _firestore
          .collection('bookedSlots')
          .doc(_slotId(day, appointment.timeSlot)),
    );
    await batch.commit();
  }

  @override
  Future<int> cancelExpiredAppointments({
    required DateTime today,
    int expiryDays = 2,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin user is required.');
    }

    // A single equality filter keeps this on the automatic single-field index;
    // the date window is applied in Dart, matching the day-by-day watchers.
    final snapshot = await _firestore
        .collection('appointments')
        .where('status', isEqualTo: 'scheduled')
        .get();
    final expired = expiredAppointmentsFrom(
      [
        for (final document in snapshot.docs)
          AppointmentRecord.fromDocument(document),
      ],
      today: today,
      expiryDays: expiryDays,
    );
    if (expired.isEmpty) return 0;

    final batch = _firestore.batch();
    for (final appointment in expired) {
      batch.update(_firestore.collection('appointments').doc(appointment.id), {
        'status': 'cancelled',
      });
      // Releasing the slot lets another customer book the same time.
      batch.delete(
        _firestore
            .collection('bookedSlots')
            .doc(
              _slotId(
                _dateOnly(appointment.appointmentDate),
                appointment.timeSlot,
              ),
            ),
      );
    }
    await batch.commit();
    return expired.length;
  }

  @override
  Future<void> updateOwnAppointment(
    String appointmentId, {
    String? customerName,
    String? issueDescription,
    String? phone,
    XFile? photo,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated user is required to update.');
    }

    String? photoPath;
    try {
      if (photo != null) {
        final reference = _storage
            .ref('appointment-photos/${user.uid}/$appointmentId')
            .child(_safeFileName(photo.name));
        final Uint8List bytes = await photo.readAsBytes();
        await reference.putData(
          bytes,
          SettableMetadata(contentType: _contentType(photo.name)),
        );
        photoPath = reference.fullPath;
      }

      final updates = <String, Object>{
        if (customerName != null) 'customerName': customerName.trim(),
        if (issueDescription != null)
          'issueDescription': issueDescription.trim(),
        // The display form and its digits are written together so the block
        // list keeps matching however the number was punctuated.
        if (phone != null) 'phone': formatPhoneNumber(phone),
        if (phone != null) 'phoneDigits': phoneDigits(phone),
        'photoPath': ?photoPath,
      };
      if (updates.isEmpty) return;

      await _firestore
          .collection('appointments')
          .doc(appointmentId)
          .update(updates);
    } catch (_) {
      // Do not leave an orphaned object behind when the document write fails.
      if (photoPath != null) {
        try {
          await _storage.ref(photoPath).delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Refuses the booking when the customer has reached a [BookingLimits] cap.
  ///
  /// Counts only the customer's own appointments; a customer with no
  /// appointments has nothing to count and is never blocked. Admins are
  /// exempt (see [BookingLimits.adminsExempt]) so they can book on a
  /// customer's behalf and create test appointments.
  Future<void> _ensureWithinBookingLimits(User user) async {
    final token = await user.getIdTokenResult();
    if (!BookingLimits.appliesTo(isAdmin: token.claims?['admin'] == true)) {
      return;
    }

    final snapshot = await _firestore
        .collection('appointments')
        .where('userId', isEqualTo: user.uid)
        .get();
    final counts = countAppointmentsTowardsLimits(
      snapshot.docs.map((document) {
        final data = document.data();
        return (
          status: data['status'] as String? ?? '',
          appointmentDate: (data['appointmentDate'] as Timestamp?)?.toDate(),
        );
      }),
      year: DateTime.now().year,
    );
    final limit = BookingLimits.violatedBy(
      scheduledCount: counts.scheduledCount,
      appointmentsThisYear: counts.appointmentsThisYear,
    );
    if (limit != null) {
      throw BookingLimitExceededException(limit);
    }
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  // Deterministic ID: a date+slot can only be taken once.
  String _slotId(DateTime day, String slot) {
    final month = day.month.toString().padLeft(2, '0');
    final dayOfMonth = day.day.toString().padLeft(2, '0');
    final slotKey = slot.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
    return 'slot-${day.year}$month$dayOfMonth-$slotKey';
  }

  String _safeFileName(String name) =>
      name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  String _contentType(String name) {
    final extension = name.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
  }
}
