import 'package:bserv/app/app_config.dart';
import 'package:bserv/data/maintenance/maintenance_reminder_repository.dart';
import 'package:bserv/services/maintenance_sms.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the maintenance configuration', () {
    test('every rule has a stable id, a label and a message', () {
      for (final MapEntry(key: serviceType, value: rules)
          in MaintenanceCalendar.rulesByServiceType.entries) {
        final ids = <String>{};
        for (final rule in rules) {
          expect(rule.id, isNotEmpty, reason: serviceType);
          expect(rule.label, isNotEmpty, reason: serviceType);
          expect(rule.message, isNotEmpty, reason: serviceType);
          expect(
            ids.add(rule.id),
            isTrue,
            reason: 'duplicate rule id ${rule.id} on $serviceType',
          );
        }
      }
    });

    test('every rule belongs to a service type the catalog offers', () {
      final storageValues = {
        for (final type in ServiceCatalog.serviceTypes.values)
          type.storageValue,
      };
      for (final serviceType in MaintenanceCalendar.rulesByServiceType.keys) {
        expect(storageValues, contains(serviceType));
      }
    });

    test('the look-ahead window stays short', () {
      expect(MaintenanceCalendar.lookAheadDays, greaterThan(0));
      expect(
        MaintenanceCalendar.lookAheadDays,
        lessThanOrEqualTo(90),
        reason: 'a longer window fills the screen with far-off reminders',
      );
    });

    test('a service type without rules has no maintenance calendar', () {
      expect(MaintenanceCalendar.rulesFor('furnace repair'), isEmpty);
      expect(MaintenanceCalendar.ruleFor('furnace repair', 'annual'), isNull);
    });

    test('a rule can be looked up by its service type and id', () {
      for (final MapEntry(key: serviceType, value: rules)
          in MaintenanceCalendar.rulesByServiceType.entries) {
        for (final rule in rules) {
          expect(MaintenanceCalendar.ruleFor(serviceType, rule.id), same(rule));
        }
      }
    });
  });

  group('YearlyInMonth', () {
    // A boiler installed in February, reminded every October.
    final completedOn = DateTime(2026, 2, 15);
    const rule = MaintenanceRule(
      id: 'annual-boiler-service',
      label: 'Annual boiler service',
      message: 'Hi {customerName}',
      repeat: YearlyInMonth(DateTime.october),
    );

    test('uses the completion day in the requested month', () {
      expect(
        rule.firstDueOnOrAfter(completedOn, DateTime(2026, 9, 20)),
        DateTime(2026, 10, 15),
      );
    });

    test('looks forward to next year once this year has passed', () {
      expect(
        rule.firstDueOnOrAfter(completedOn, DateTime(2026, 11, 5)),
        DateTime(2027, 10, 15),
      );
    });

    test('is due on the day itself', () {
      expect(
        rule.firstDueOnOrAfter(completedOn, DateTime(2026, 10, 15)),
        DateTime(2026, 10, 15),
      );
    });

    test('the next occurrence is strictly after the current one', () {
      expect(
        rule.nextDueAfter(completedOn, DateTime(2026, 9, 20)),
        DateTime(2026, 10, 15),
      );
      expect(
        rule.nextDueAfter(completedOn, DateTime(2026, 10, 15)),
        DateTime(2027, 10, 15),
      );
    });

    test('clamps a 31st completion to the end of a shorter month', () {
      const septemberRule = MaintenanceRule(
        id: 'september-service',
        label: 'September service',
        message: 'Hi {customerName}',
        repeat: YearlyInMonth(DateTime.september),
      );
      expect(
        septemberRule.firstDueOnOrAfter(
          DateTime(2026, 1, 31),
          DateTime(2026, 1, 31),
        ),
        DateTime(2026, 9, 30),
      );
    });
  });

  group('EveryDays', () {
    final completedOn = DateTime(2026, 1, 1);
    const rule = MaintenanceRule(
      id: 'filter-change',
      label: 'Filter change',
      message: 'Hi {customerName}',
      repeat: EveryDays(30),
    );

    test('the first occurrence is one interval after completion', () {
      expect(
        rule.firstDueOnOrAfter(completedOn, DateTime(2026, 1, 10)),
        DateTime(2026, 1, 31),
      );
    });

    test('a missed occurrence rolls to the next interval after today', () {
      expect(
        rule.firstDueOnOrAfter(completedOn, DateTime(2026, 2, 15)),
        DateTime(2026, 3, 2),
      );
    });

    test('the next occurrence is strictly after the given date', () {
      expect(
        rule.nextDueAfter(completedOn, DateTime(2026, 1, 31)),
        DateTime(2026, 3, 2),
      );
    });

    test('an overdue reminder rolls to the next interval', () {
      expect(
        rule.nextDueAfter(completedOn, DateTime(2026, 2, 15)),
        DateTime(2026, 3, 2),
      );
    });

    test('a reminder still in the future rolls past that occurrence', () {
      // Today is 2026-02-15 and the reminder already sits on 2026-03-02, the
      // occurrence after today. Skipping it must move it to 2026-04-01 instead
      // of leaving it where it is, which was the old behaviour.
      expect(
        rule.nextDueAfter(completedOn, DateTime(2026, 3, 2)),
        DateTime(2026, 4, 1),
      );
    });

    test('an invalid interval never comes due', () {
      const zero = MaintenanceRule(
        id: 'zero',
        label: 'Zero',
        message: 'Hi',
        repeat: EveryDays(0),
      );
      expect(zero.firstDueOnOrAfter(completedOn, completedOn), isNull);
      expect(zero.nextDueAfter(completedOn, completedOn), isNull);
    });
  });

  group('OnceAfterDays', () {
    final completedOn = DateTime(2026, 1, 1);
    const rule = MaintenanceRule(
      id: 'check-up',
      label: 'Check-up',
      message: 'Hi {customerName}',
      repeat: OnceAfterDays(30),
    );

    test('comes due once and then stays in the past', () {
      expect(
        rule.firstDueOnOrAfter(completedOn, DateTime(2026, 1, 10)),
        DateTime(2026, 1, 31),
      );
      expect(rule.firstDueOnOrAfter(completedOn, DateTime(2026, 2, 1)), isNull);
      expect(rule.nextDueAfter(completedOn, DateTime(2026, 1, 10)), isNull);
    });
  });

  group('nextReminderDueOn', () {
    MaintenanceReminder reminder({
      required String serviceType,
      required String ruleId,
      required DateTime completedOn,
      required DateTime dueOn,
    }) => MaintenanceReminder(
      id: 'appointment__$ruleId',
      appointmentId: 'appointment',
      ruleId: ruleId,
      ruleLabel: 'Rule',
      customerName: 'Jordan',
      phone: '416-555-0182',
      serviceType: serviceType,
      completedOn: completedOn,
      dueOn: dueOn,
      message: 'Hi Jordan',
    );

    test('rolls past the occurrence the reminder is currently on', () {
      // A boiler installed on 2026-02-15 is reminded every October and is
      // already sitting on 2026-10-15. Skipping it must move it to
      // 2027-10-15 even though that 2026 date has not arrived yet.
      final next = nextReminderDueOn(
        reminder(
          serviceType: 'boiler install',
          ruleId: 'annual-boiler-service',
          completedOn: DateTime(2026, 2, 15),
          dueOn: DateTime(2026, 10, 15),
        ),
      );
      expect(next, DateTime(2027, 10, 15));
    });

    test('always moves a recurring reminder strictly forward', () {
      // Assert only forward progress so the test survives a change to the
      // repeat rule configured for this service type.
      final dueOn = DateTime(2026, 3, 22);
      final next = nextReminderDueOn(
        reminder(
          serviceType: 'maintain heat',
          ruleId: 'annual-heating-service',
          completedOn: DateTime(2026, 1, 1),
          dueOn: dueOn,
        ),
      );
      expect(next, isNotNull);
      expect(next!.isAfter(dueOn), isTrue);
    });

    test('stops a reminder whose rule is no longer configured', () {
      expect(
        nextReminderDueOn(
          reminder(
            serviceType: 'boiler install',
            ruleId: 'removed-rule',
            completedOn: DateTime(2026, 2, 15),
            dueOn: DateTime(2026, 10, 15),
          ),
        ),
        isNull,
      );
    });
  });

  group('sentRolloverDue', () {
    MaintenanceReminder reminder({
      String? lastAction,
      DateTime? lastActionAt,
      bool stopped = false,
    }) => MaintenanceReminder(
      id: 'appointment__annual-boiler-service',
      appointmentId: 'appointment',
      ruleId: 'annual-boiler-service',
      ruleLabel: 'Annual boiler service',
      customerName: 'Jordan',
      phone: '416-555-0182',
      serviceType: 'boiler install',
      completedOn: DateTime(2026, 2, 15),
      dueOn: DateTime(2026, 10, 15),
      message: 'Hi Jordan',
      stopped: stopped,
      lastAction: lastAction,
      lastActionAt: lastActionAt,
    );

    test('keeps the card on the send day and rolls forward the next day', () {
      final sent = reminder(
        lastAction: 'sent',
        lastActionAt: DateTime(2026, 10, 5, 23, 30),
      );
      expect(sentRolloverDue(sent, DateTime(2026, 10, 5, 8)), isFalse);
      expect(sentRolloverDue(sent, DateTime(2026, 10, 6, 8)), isTrue);
    });

    test('ignores reminders that were not sent', () {
      expect(sentRolloverDue(reminder(), DateTime(2026, 10, 6)), isFalse);
      expect(
        sentRolloverDue(
          reminder(
            lastAction: 'dismissed',
            lastActionAt: DateTime(2026, 10, 5),
          ),
          DateTime(2026, 10, 6),
        ),
        isFalse,
      );
    });

    test('ignores stopped reminders and sends without a timestamp', () {
      expect(
        sentRolloverDue(
          reminder(
            lastAction: 'sent',
            lastActionAt: DateTime(2026, 10, 5),
            stopped: true,
          ),
          DateTime(2026, 10, 6),
        ),
        isFalse,
      );
      expect(
        sentRolloverDue(reminder(lastAction: 'sent'), DateTime(2026, 10, 6)),
        isFalse,
      );
    });

    test('wasSent only matches the sent marker', () {
      expect(reminder(lastAction: 'sent').wasSent, isTrue);
      expect(reminder(lastAction: 'dismissed').wasSent, isFalse);
      expect(reminder().wasSent, isFalse);
    });
  });

  test('messageFor fills in the customer name', () {
    const rule = MaintenanceRule(
      id: 'welcome',
      label: 'Welcome',
      message: 'Hi {customerName}, welcome aboard.',
      repeat: OnceAfterDays(1),
    );
    expect(rule.messageFor('  Jordan '), 'Hi Jordan, welcome aboard.');
  });

  group('maintenanceSmsUri', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('addresses the stored number and pre-fills the body on Android', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final uri = maintenanceSmsUri(
        phone: '416-555-0182',
        message: 'Hi there & welcome',
      );
      expect(uri, isNotNull);
      expect(uri!.scheme, 'sms');
      expect(uri.path, '4165550182');
      expect(uri.queryParameters['body'], 'Hi there & welcome');
    });

    test('uses the iOS separator before the body', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final uri = maintenanceSmsUri(phone: '416-555-0182', message: 'Hello');
      expect(uri.toString(), 'sms:4165550182&body=Hello');
    });

    test('has nothing to address when the number has no digits', () {
      expect(maintenanceSmsUri(phone: '', message: 'Hello'), isNull);
      expect(maintenanceSmsUri(phone: 'n/a', message: 'Hello'), isNull);
    });
  });
}
