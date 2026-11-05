import 'package:bserv/data/appointments/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// The record shape [countAppointmentsTowardsLimits] accepts.
typedef _CountableAppointment = ({String status, DateTime? appointmentDate});

void main() {
  group('countAppointmentsTowardsLimits', () {
    test('no appointments counts nothing', () {
      final counts = countAppointmentsTowardsLimits(
        const <_CountableAppointment>[],
        year: 2026,
      );
      expect(counts.scheduledCount, 0);
      expect(counts.appointmentsThisYear, 0);
    });

    test('scheduled appointments count towards both caps', () {
      final counts = countAppointmentsTowardsLimits([
        (status: 'scheduled', appointmentDate: DateTime(2026, 3, 2)),
        (status: 'scheduled', appointmentDate: DateTime(2026, 9, 14)),
      ], year: 2026);
      expect(counts.scheduledCount, 2);
      expect(counts.appointmentsThisYear, 2);
    });

    test('only scheduled appointments count towards the scheduled cap', () {
      final counts = countAppointmentsTowardsLimits([
        (status: 'scheduled', appointmentDate: DateTime(2026, 1, 5)),
        (status: 'completed', appointmentDate: DateTime(2026, 2, 6)),
        (status: 'cancelled', appointmentDate: DateTime(2026, 2, 7)),
        (status: 'blockedoff', appointmentDate: DateTime(2026, 2, 8)),
      ], year: 2026);
      expect(counts.scheduledCount, 1);
      expect(counts.appointmentsThisYear, 4);
    });

    test('appointments outside the counted year are ignored by year', () {
      final counts = countAppointmentsTowardsLimits([
        (status: 'scheduled', appointmentDate: DateTime(2025, 12, 31)),
        (status: 'scheduled', appointmentDate: DateTime(2026, 1, 1)),
        (status: 'cancelled', appointmentDate: DateTime(2027, 1, 1)),
      ], year: 2026);
      expect(counts.scheduledCount, 2);
      expect(counts.appointmentsThisYear, 1);
    });

    test('an appointment without a date still counts as scheduled', () {
      final counts = countAppointmentsTowardsLimits([
        (status: 'scheduled', appointmentDate: null),
      ], year: 2026);
      expect(counts.scheduledCount, 1);
      expect(counts.appointmentsThisYear, 0);
    });
  });
}
