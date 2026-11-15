import 'package:bserv/data/appointments/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AppointmentRecord record({
    required String id,
    required DateTime appointmentDate,
    String status = 'scheduled',
    DateTime? createdAt,
  }) {
    return AppointmentRecord(
      id: id,
      appointmentDate: appointmentDate,
      timeSlot: '9 am - 11 am',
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
}
