import 'package:bserv/data/appointments/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AppointmentRecord record({
    required String id,
    required DateTime appointmentDate,
    String status = 'scheduled',
    String timeSlot = '9 am - 11 am',
    DateTime? createdAt,
  }) {
    return AppointmentRecord(
      id: id,
      appointmentDate: appointmentDate,
      timeSlot: timeSlot,
      customerName: 'Customer',
      phone: '416-555-0100',
      streetAddress: '12 King St',
      city: 'Toronto',
      postalCode: 'M5H 1A1',
      issueDescription: 'Issue',
      status: status,
      createdAt: createdAt ?? DateTime(2026, 1, 1),
    );
  }

  final today = DateTime(2026, 11, 6);

  group('nextAppointmentFrom', () {
    test('returns null when there are no appointments', () {
      expect(nextAppointmentFrom(const [], today: today), isNull);
    });

    test('prefers the soonest scheduled appointment on or after today', () {
      final appointments = [
        record(id: 'later', appointmentDate: DateTime(2026, 11, 10)),
        record(id: 'sooner', appointmentDate: DateTime(2026, 11, 7)),
      ];

      expect(nextAppointmentFrom(appointments, today: today)!.id, 'sooner');
    });

    test(
      'ignores cancelled and completed when a scheduled one is upcoming',
      () {
        final appointments = [
          record(
            id: 'cancelled-upcoming',
            appointmentDate: DateTime(2026, 11, 7),
            status: 'cancelled',
          ),
          record(
            id: 'completed-upcoming',
            appointmentDate: DateTime(2026, 11, 7),
            status: 'completed',
          ),
          record(
            id: 'scheduled-upcoming',
            appointmentDate: DateTime(2026, 11, 8),
          ),
        ];

        expect(
          nextAppointmentFrom(appointments, today: today)!.id,
          'scheduled-upcoming',
        );
      },
    );

    test('treats an appointment on the current day as upcoming', () {
      final appointments = [
        record(id: 'today', appointmentDate: DateTime(2026, 11, 6)),
      ];

      expect(nextAppointmentFrom(appointments, today: today)!.id, 'today');
    });

    test('falls back to the most recently dated appointment in any status', () {
      final appointments = [
        record(
          id: 'older-cancelled',
          appointmentDate: DateTime(2026, 9, 1),
          status: 'cancelled',
        ),
        record(
          id: 'newer-completed',
          appointmentDate: DateTime(2026, 10, 20),
          status: 'completed',
        ),
      ];

      expect(
        nextAppointmentFrom(appointments, today: today)!.id,
        'newer-completed',
      );
    });

    test('breaks upcoming same-day ties by createdAt', () {
      final appointments = [
        record(
          id: 'earlier-created',
          appointmentDate: DateTime(2026, 11, 7),
          createdAt: DateTime(2026, 1, 1),
        ),
        record(
          id: 'later-created',
          appointmentDate: DateTime(2026, 11, 7),
          createdAt: DateTime(2026, 1, 2),
        ),
      ];

      expect(
        nextAppointmentFrom(appointments, today: today)!.id,
        'earlier-created',
      );
    });

    test('breaks fallback same-day ties by the most recent createdAt', () {
      final appointments = [
        record(
          id: 'older-created',
          appointmentDate: DateTime(2026, 9, 1),
          status: 'cancelled',
          createdAt: DateTime(2026, 1, 1),
        ),
        record(
          id: 'newer-created',
          appointmentDate: DateTime(2026, 9, 1),
          status: 'cancelled',
          createdAt: DateTime(2026, 1, 2),
        ),
      ];

      expect(
        nextAppointmentFrom(appointments, today: today)!.id,
        'newer-created',
      );
    });

    test('ignores the time-of-day when comparing dates', () {
      final appointments = [
        record(id: 'later-day', appointmentDate: DateTime(2026, 11, 7, 23, 59)),
        record(id: 'today', appointmentDate: DateTime(2026, 11, 6, 1, 0)),
      ];

      expect(nextAppointmentFrom(appointments, today: today)!.id, 'today');
    });
  });

  group('pastAppointmentsFrom', () {
    test('returns nothing when there are no appointments', () {
      expect(pastAppointmentsFrom(const [], today: today), isEmpty);
    });

    test('keeps only appointments strictly before today', () {
      final appointments = [
        record(id: 'yesterday', appointmentDate: DateTime(2026, 11, 5)),
        record(id: 'today', appointmentDate: DateTime(2026, 11, 6)),
        record(id: 'tomorrow', appointmentDate: DateTime(2026, 11, 7)),
      ];

      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['yesterday'],
      );
    });

    test('drops appointments older than three years', () {
      final appointments = [
        record(id: 'recent', appointmentDate: DateTime(2026, 10, 1)),
        record(id: 'ancient', appointmentDate: DateTime(2023, 11, 5)),
        record(id: 'three-years-ago', appointmentDate: DateTime(2023, 11, 6)),
      ];

      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['recent', 'three-years-ago'],
      );
    });

    test('sorts newest first so the earliest sits at the bottom', () {
      final appointments = [
        record(id: 'older', appointmentDate: DateTime(2026, 9, 1)),
        record(id: 'newer', appointmentDate: DateTime(2026, 10, 20)),
        record(id: 'middle', appointmentDate: DateTime(2026, 10, 5)),
      ];

      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['newer', 'middle', 'older'],
      );
    });

    test('includes every status, not only scheduled', () {
      final appointments = [
        record(
          id: 'cancelled',
          appointmentDate: DateTime(2026, 9, 1),
          status: 'cancelled',
        ),
        record(
          id: 'completed',
          appointmentDate: DateTime(2026, 10, 1),
          status: 'completed',
        ),
        record(id: 'scheduled', appointmentDate: DateTime(2026, 8, 1)),
      ];

      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['completed', 'cancelled', 'scheduled'],
      );
    });

    test('orders slots within a day latest first', () {
      final appointments = [
        record(
          id: 'morning',
          appointmentDate: DateTime(2026, 11, 5),
          timeSlot: '9 am - 11 am',
        ),
        record(
          id: 'evening',
          appointmentDate: DateTime(2026, 11, 5),
          timeSlot: '3 pm - 5 pm',
        ),
        record(
          id: 'midday',
          appointmentDate: DateTime(2026, 11, 5),
          timeSlot: '11 am - 1 pm',
        ),
        record(
          id: 'afternoon',
          appointmentDate: DateTime(2026, 11, 5),
          timeSlot: '1 pm - 3 pm',
        ),
      ];

      // Slots are labels, so read the start time: 11 am is not "after" 9 am
      // just because '9' sorts above '1' as text.
      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['evening', 'afternoon', 'midday', 'morning'],
      );
    });

    test('compares the date before the time slot', () {
      final appointments = [
        record(
          id: 'older-evening',
          appointmentDate: DateTime(2026, 11, 4),
          timeSlot: '3 pm - 5 pm',
        ),
        record(
          id: 'newer-morning',
          appointmentDate: DateTime(2026, 11, 5),
          timeSlot: '9 am - 11 am',
        ),
      ];

      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['newer-morning', 'older-evening'],
      );
    });

    test('puts slots without a readable start time after the timed ones', () {
      final appointments = [
        record(
          id: 'untimed',
          appointmentDate: DateTime(2026, 11, 5),
          timeSlot: 'Morning',
        ),
        record(
          id: 'morning',
          appointmentDate: DateTime(2026, 11, 5),
          timeSlot: '9 am - 11 am',
        ),
      ];

      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['morning', 'untimed'],
      );
    });

    test('breaks same-day, same-slot ties by createdAt', () {
      final appointments = [
        record(
          id: 'earlier-created',
          appointmentDate: DateTime(2026, 11, 5),
          createdAt: DateTime(2026, 1, 1),
        ),
        record(
          id: 'later-created',
          appointmentDate: DateTime(2026, 11, 5),
          createdAt: DateTime(2026, 1, 2),
        ),
      ];

      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['later-created', 'earlier-created'],
      );
    });

    test('ignores the time-of-day when comparing dates', () {
      final appointments = [
        record(
          id: 'later-time-earlier-created',
          appointmentDate: DateTime(2026, 11, 5, 23, 59),
          createdAt: DateTime(2026, 1, 1),
        ),
        record(
          id: 'earlier-time-later-created',
          appointmentDate: DateTime(2026, 11, 5, 0, 1),
          createdAt: DateTime(2026, 1, 2),
        ),
      ];

      // Same day, so the time-of-day is ignored and createdAt breaks the tie.
      expect(
        pastAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['earlier-time-later-created', 'later-time-earlier-created'],
      );
    });
  });

  group('expiredAppointmentsFrom', () {
    test('cutoff is two days before today, at midnight', () {
      expect(
        expiredAppointmentCutoff(DateTime(2026, 11, 6, 15, 30)),
        DateTime(2026, 11, 4),
      );
      expect(
        expiredAppointmentCutoff(DateTime(2026, 11, 6), expiryDays: 5),
        DateTime(2026, 11, 1),
      );
    });

    test('returns nothing when there are no appointments', () {
      expect(expiredAppointmentsFrom(const [], today: today), isEmpty);
    });

    test('cancels appointments dated two or more days in the past', () {
      final appointments = [
        record(id: 'exactly-two-days', appointmentDate: DateTime(2026, 11, 4)),
        record(id: 'older', appointmentDate: DateTime(2026, 11, 1)),
        record(id: 'yesterday', appointmentDate: DateTime(2026, 11, 5)),
        record(id: 'today', appointmentDate: DateTime(2026, 11, 6)),
        record(id: 'tomorrow', appointmentDate: DateTime(2026, 11, 7)),
      ];

      expect(
        expiredAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['exactly-two-days', 'older'],
      );
    });

    test('ignores appointments that are no longer scheduled', () {
      final appointments = [
        record(
          id: 'cancelled',
          appointmentDate: DateTime(2026, 9, 1),
          status: 'cancelled',
        ),
        record(
          id: 'completed',
          appointmentDate: DateTime(2026, 9, 2),
          status: 'completed',
        ),
        record(
          id: 'blockedoff',
          appointmentDate: DateTime(2026, 9, 3),
          status: 'blockedoff',
        ),
        record(id: 'scheduled', appointmentDate: DateTime(2026, 9, 4)),
      ];

      expect(
        expiredAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['scheduled'],
      );
    });

    test('honours a custom expiry window', () {
      final appointments = [
        record(id: 'three-days', appointmentDate: DateTime(2026, 11, 3)),
        record(id: 'two-days', appointmentDate: DateTime(2026, 11, 4)),
      ];

      expect(
        expiredAppointmentsFrom(
          appointments,
          today: today,
          expiryDays: 3,
        ).map((a) => a.id),
        ['three-days'],
      );
    });

    test('ignores the time-of-day when comparing dates', () {
      final appointments = [
        record(
          id: 'late-boundary',
          appointmentDate: DateTime(2026, 11, 4, 23, 59),
        ),
      ];

      expect(
        expiredAppointmentsFrom(appointments, today: today).map((a) => a.id),
        ['late-boundary'],
      );
    });
  });
}
