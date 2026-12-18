// ============================================================================
// APP CONFIGURATION - adjust business settings here.
// Values are compile-time constants: change them, then rebuild the app.
// ============================================================================

/// Which days customers can book and how far ahead.
abstract final class BookingSchedule {
  /// Days of the week the service operates (`DateTime.monday` is 1 ... `sunday` is 7).
  ///
  /// This is the only place the working week is set: add or remove a weekday to
  /// widen, shorten or shift it. Every calendar, booking and cancellation rule
  /// follows this set, so leave at least one day out.
  static const Set<int> workingWeekdays = {
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  };

  /// How many months ahead of today appointments can be booked.
  static const int monthsAhead = 3;

  /// Customers cannot book sooner than this many days from today
  /// (2 = the day after tomorrow). The admin can still block off earlier days.
  static const int minimumLeadDays = 2;

  /// Customers may cancel no later than this many working days before the
  /// appointment date. Days outside [workingWeekdays] are skipped when counting
  /// back.
  static const int cancellationLeadWorkdays = 3;

  static DateTime lastBookableDate(DateTime today) =>
      DateTime(today.year, today.month + monthsAhead, today.day);

  static DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  /// A working day inside the calendar range. [today] and [date] must be date-only.
  static bool isWorkingDate(DateTime date, {required DateTime today}) =>
      !date.isBefore(today) &&
      !date.isAfter(lastBookableDate(today)) &&
      workingWeekdays.contains(date.weekday);

  /// A working day a customer may book, respecting [minimumLeadDays].
  static bool isBookableDate(DateTime date, {required DateTime today}) =>
      isWorkingDate(date, today: today) &&
      !date.isBefore(_addDays(today, minimumLeadDays));

  /// First working day on or after [today]; a valid initial date for admin calendars.
  static DateTime firstWorkingDate(DateTime today) => _nextWorkingDay(today);

  /// First day a customer may book; a valid initial customer calendar date.
  static DateTime firstBookableDate(DateTime today) =>
      _nextWorkingDay(_addDays(today, minimumLeadDays));

  static DateTime _nextWorkingDay(DateTime from) {
    var day = from;
    while (!workingWeekdays.contains(day.weekday)) {
      day = _addDays(day, 1);
    }
    return day;
  }

  /// The last day a customer may cancel an appointment booked for
  /// [appointmentDate]; counts back [cancellationLeadWorkdays] working days.
  static DateTime cancellationDeadline(DateTime appointmentDate) {
    var day = appointmentDate;
    var remaining = cancellationLeadWorkdays;
    while (remaining > 0) {
      day = _addDays(day, -1);
      if (workingWeekdays.contains(day.weekday)) remaining--;
    }
    return day;
  }

  /// Whether a customer may still cancel on [today]. Both dates must be
  /// date-only; the deadline itself is inclusive.
  static bool isCancellableOn(
    DateTime appointmentDate, {
    required DateTime today,
  }) => !today.isAfter(cancellationDeadline(appointmentDate));
}

// ============================================================================
// BOOKING LIMITS - cap how many appointments a customer may hold, so a single
// account cannot abuse the booking flow (for example by reserving every slot
// or re-booking over and over). Checked when a booking is submitted.
// ============================================================================

/// Hard caps on how many appointments a customer may hold.
///
/// A booking is refused when either cap has already been reached, so lower a
/// value to tighten the rule or raise it to loosen it, then rebuild the app.
/// Admins are exempt by default: they book on a customer's behalf and create
/// test appointments.
abstract final class BookingLimits {
  /// Maximum number of appointments a customer may have whose appointment date
  /// falls in the current calendar year, counting appointments in any status
  /// (scheduled, completed or cancelled).
  static const int maxAppointmentsPerYear = 12;

  /// Maximum number of appointments a customer may have at the same time in
  /// the `scheduled` status.
  static const int maxScheduledAppointments = 2;

  /// Whether admins are exempt from both caps.
  ///
  /// Admins schedule appointments on a customer's behalf and create test
  /// appointments, so the caps are skipped for them. Set this to false to hold
  /// admins to the same caps as customers.
  static const bool adminsExempt = true;

  /// Whether the caps apply to the given user.
  ///
  /// Admins skip the caps only while [adminsExempt] is enabled.
  static bool appliesTo({required bool isAdmin}) => !(adminsExempt && isAdmin);

  /// The first cap reached by the given counts, or null when a booking is
  /// still allowed.
  ///
  /// [scheduledCount] is the customer's appointments still `scheduled`;
  /// [appointmentsThisYear] is every appointment dated this calendar year, in
  /// any status. The scheduled cap is reported first because it is the more
  /// immediate reason a new booking is blocked.
  static BookingLimit? violatedBy({
    required int scheduledCount,
    required int appointmentsThisYear,
  }) {
    if (scheduledCount >= maxScheduledAppointments) {
      return BookingLimit.scheduledAppointments;
    }
    if (appointmentsThisYear >= maxAppointmentsPerYear) {
      return BookingLimit.appointmentsPerYear;
    }
    return null;
  }
}

/// The kind of [BookingLimits] cap a booking has run into.
enum BookingLimit {
  /// The customer already holds the maximum number of scheduled appointments.
  scheduledAppointments,

  /// The customer already has the maximum number of appointments this year.
  appointmentsPerYear,
}

// ============================================================================
// SERVICES OFFERED - edit the service types shown on the landing page here.
// ============================================================================

/// The service types a booking can be started for, keyed by a unique id.
///
/// This is the only place a service type is added or removed: give each entry a
/// unique id, the `storageValue` written to the appointment document, and the
/// `label` customers and admins see. The first entry is the default selection on
/// the landing page; the dropdown, the booking flow, and the appointment
/// screens all follow automatically.
///
/// Removing a type is safe: appointments already saved with its storage value
/// keep showing that value in the order they were stored.
abstract final class ServiceCatalog {
  static const Map<String, ({String storageValue, String label})> serviceTypes =
      {
        'heatingSystemMaintenance': (
          storageValue: 'maintain heat',
          label: 'Heating system maintenance',
        ),
        'furnaceInstall': (
          storageValue: 'furnace install',
          label: 'Furnace installation',
        ),
        'boilerInstall': (
          storageValue: 'boiler install',
          label: 'Boiler installation',
        ),
        'acInstall': (
          storageValue: 'ac install',
          label: 'Air-conditioner installation',
        ),
      };
}

// ============================================================================
// MAINTENANCE CALENDAR - edit the reminders a completed service creates, and
// how far ahead the Maintenance screen looks.
// ============================================================================

/// How a [MaintenanceRule] comes due after a service was completed.
sealed class MaintenanceRepeat {
  const MaintenanceRepeat();
}

/// A single reminder this many days after the service was completed.
class OnceAfterDays extends MaintenanceRepeat {
  const OnceAfterDays(this.days);

  final int days;
}

/// A reminder every [days] days, counted from the day the service was
/// completed.
class EveryDays extends MaintenanceRepeat {
  const EveryDays(this.days);

  final int days;
}

/// A reminder every year in [month], on the same day of the month as the
/// service was completed (clamped in shorter months).
///
/// This is the "same month every year" pattern: a boiler installed on
/// 15 February gets its first reminder on 15 October, then every October after,
/// however late in the year the admin first opens the Maintenance screen.
class YearlyInMonth extends MaintenanceRepeat {
  const YearlyInMonth(this.month);

  /// One-based month, so `DateTime.october` reads naturally here.
  final int month;
}

/// One recurring maintenance reminder a completed service can create.
class MaintenanceRule {
  const MaintenanceRule({
    required this.id,
    required this.label,
    required this.message,
    required this.repeat,
  });

  /// Stable id stored with every reminder; keep it unchanged once reminders
  /// have been created, because it identifies the rule when they roll forward.
  final String id;

  /// Short name shown on the Maintenance screen, for example
  /// `Annual boiler service`.
  final String label;

  /// The pre-filled SMS the admin sends. `{customerName}` is replaced with the
  /// customer's name when the reminder is created; the admin can still edit the
  /// text before sending.
  final String message;

  /// When the reminder comes due, and how it repeats.
  final MaintenanceRepeat repeat;

  /// [message] with `{customerName}` filled in.
  String messageFor(String customerName) =>
      message.replaceAll('{customerName}', customerName.trim());

  /// The first occurrence of this rule on or after [today], for a service
  /// completed on [completedOn]. Null when a one-off reminder is already past.
  ///
  /// Both dates must be date-only. Recurring rules always look forward, so a
  /// missed occurrence is skipped rather than shown as overdue.
  DateTime? firstDueOnOrAfter(DateTime completedOn, DateTime today) {
    switch (repeat) {
      case OnceAfterDays(:final days):
        final due = MaintenanceCalendar._addDays(completedOn, days);
        return due.isBefore(today) ? null : due;
      case EveryDays(:final days):
        if (days <= 0) return null;
        // The smallest occurrence on or after today, so a reminder that lands
        // exactly on today still counts.
        final elapsed = MaintenanceCalendar._daysBetween(completedOn, today);
        final steps = elapsed <= 0 ? 1 : (elapsed + days - 1) ~/ days;
        return MaintenanceCalendar._addDays(completedOn, steps * days);
      case YearlyInMonth(:final month):
        final candidate = MaintenanceCalendar._clampDay(
          today.year,
          month,
          completedOn.day,
        );
        return candidate.isBefore(today)
            ? MaintenanceCalendar._clampDay(
                today.year + 1,
                month,
                completedOn.day,
              )
            : candidate;
    }
  }

  /// The occurrence strictly after [after], used when the admin sends or skips
  /// the current reminder.
  ///
  /// [after] is the reminder's current due date, not today: skipping a reminder
  /// whose due date is still in the future must move it past that occurrence
  /// instead of leaving it in place (or moving it backwards). Null when the
  /// rule does not repeat.
  ///
  /// Both dates must be date-only.
  DateTime? nextDueAfter(DateTime completedOn, DateTime after) {
    switch (repeat) {
      case OnceAfterDays():
        return null;
      case EveryDays(:final days):
        if (days <= 0) return null;
        final elapsed = MaintenanceCalendar._daysBetween(completedOn, after);
        final steps = elapsed < days ? 1 : elapsed ~/ days + 1;
        return MaintenanceCalendar._addDays(completedOn, steps * days);
      case YearlyInMonth(:final month):
        final candidate = MaintenanceCalendar._clampDay(
          after.year,
          month,
          completedOn.day,
        );
        return candidate.isAfter(after)
            ? candidate
            : MaintenanceCalendar._clampDay(
                after.year + 1,
                month,
                completedOn.day,
              );
    }
  }
}

/// The maintenance reminders completed services create.
///
/// Reminders are generated lazily when the admin opens the Maintenance screen,
/// only for occurrences inside [lookAheadDays], and are stored one per
/// appointment and rule. Sending or skipping a reminder rolls it forward to its
/// next occurrence; stopping it ends the recurrence.
abstract final class MaintenanceCalendar {
  /// How many days ahead of today the Maintenance screen looks.
  ///
  /// Only reminders due on or before today plus this window are shown, and only
  /// occurrences inside the window are created, which keeps the screen short.
  /// Overdue reminders always stay visible. Set it to 0 to show only what is
  /// due today.
  static const int lookAheadDays = 60;

  /// The rules per service type, keyed by the `storageValue` in
  /// [ServiceCatalog.serviceTypes].
  ///
  /// A type with no entry here never creates reminders, which is right for
  /// repairs and for services with no follow-up. Add an entry here when a
  /// service type should come with a maintenance calendar.
  static const Map<String, List<MaintenanceRule>> rulesByServiceType = {
    'maintain heat': [
      MaintenanceRule(
        id: 'annual-heating-service',
        label: 'Annual heating system service',
        message:
            'Hi {customerName}, it is time to book your annual heating system '
            'service before the heating season — reply to this message or call '
            'us to book it.',
        // eb: changing this for testing purposes
        //repeat: YearlyInMonth(DateTime.september),
        repeat: EveryDays(20),
      ),
    ],
    'furnace install': [
      MaintenanceRule(
        id: 'annual-furnace-service',
        label: 'Annual furnace service',
        message:
            'Hi {customerName}, thanks for choosing us for your new furnace. '
            'Your first annual furnace service is due before the heating '
            'season — reply to this message or call us to book it.',
        repeat: YearlyInMonth(DateTime.september),
      ),
    ],
    'boiler install': [
      MaintenanceRule(
        id: 'annual-boiler-service',
        label: 'Annual boiler service',
        message:
            'Hi {customerName}, thanks for choosing us for your new boiler. '
            'Your first annual boiler service is due before the heating '
            'season — reply to this message or call us to book it.',
        repeat: YearlyInMonth(DateTime.october),
      ),
    ],
    'ac install': [
      MaintenanceRule(
        id: 'annual-ac-service',
        label: 'Annual air-conditioner service',
        message:
            'Hi {customerName}, thanks for choosing us for your new air '
            'conditioner. Your annual cooling-season tune-up is due — reply to '
            'this message or call us to book it.',
        repeat: YearlyInMonth(DateTime.april),
      ),
    ],
  };

  /// The rules configured for [serviceType]; empty for types without a
  /// maintenance calendar.
  static List<MaintenanceRule> rulesFor(String serviceType) =>
      rulesByServiceType[serviceType] ?? const [];

  /// The rule [ruleId] of [serviceType], or null if it is no longer configured.
  static MaintenanceRule? ruleFor(String serviceType, String ruleId) {
    for (final rule in rulesFor(serviceType)) {
      if (rule.id == ruleId) return rule;
    }
    return null;
  }

  static DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  /// Whole calendar days from [from] to [to]. Measured in UTC so a
  /// daylight-saving shift cannot turn a 24-hour day into 23 and lose one.
  static int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  /// [day] clamped to the last day of [month], so a service completed on the
  /// 31st still gets a reminder in a 30-day month.
  static DateTime _clampDay(int year, int month, int day) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day > lastDay ? lastDay : day);
  }
}

// ============================================================================
// SERVICE AREA COVERAGE - edit the service areas, map outlines, and bookable
// postal codes here.
// ============================================================================

/// Where the business operates: how close the map opens, the outline drawn for
/// each service area on that map and the postal-code prefixes that are allowed
/// to book.
///
/// This is plain data, so coverage can be adjusted here and picked up by a
/// rebuild without touching the map or booking code.
abstract final class ServiceAreaCoverage {
  /// Zoom level the service-area map opens at, so the map starts on the GTA
  /// instead of the whole region.
  ///
  /// Each step doubles the size of everything on screen: 10 shows the GTA plus
  /// the surrounding cities, 11 (the default) fills a desktop window with the
  /// GTA while keeping all three markers on screen in any window about 470 px
  /// wide or more, and 13 and up draw the outlines large enough to tap away
  /// from the centre markers. Lower it if a narrower window clips the outer
  /// areas; the map can still be panned and zoomed by hand.
  static const double mapInitialZoom = 11;

  /// The service areas offered on the map, keyed by the id used in
  /// [areaBoundaries].
  ///
  /// This is the only place a service area is added or removed: give each entry
  /// a unique id, the marker's centre in decimal degrees, and the name shown on
  /// the map and in the booking flow. Add the matching outline to
  /// [areaBoundaries] so the area is drawn and tappable; an area with no
  /// outline still shows its marker but is not drawn as a region.
  static const Map<String, ({double latitude, double longitude, String name})>
  serviceAreas = {
    'downtown': (latitude: 43.6532, longitude: -79.3832, name: 'Downtown'),
    'etobicoke': (latitude: 43.6205, longitude: -79.5132, name: 'Etobicoke'),
    'scarborough': (
      latitude: 43.7731,
      longitude: -79.2578,
      name: 'Scarborough',
    ),
  };

  /// Outline of each service area, keyed by the id used in [serviceAreas].
  ///
  /// Coordinates are WGS84 decimal degrees written as `[latitude, longitude]`
  /// pairs - latitude first, matching `LatLng(latitude, longitude)` in the map
  /// code. Most map tools (geojson.io, "copy coordinates" in Google Maps)
  /// print the pair the other way round as `[longitude, latitude]`, so swap
  /// each pair before pasting it here.
  ///
  /// Each entry is one polygon ring: the corners listed in order around the
  /// perimeter. The ring closes automatically (the last corner joins back to
  /// the first), so the first corner must not be repeated at the end. Keeping
  /// the order clockwise (as below) is recommended.
  ///
  /// An area that is missing from this map, or that has fewer than three
  /// corners, simply renders without an outline - it is still selectable using
  /// its map marker.
  ///
  /// The squares below are placeholders centred on each area; replace them with
  /// the real street-level vertices.
  static const Map<String, List<List<double>>> areaBoundaries = {
    'downtown': [
      [43.6412, -79.3952],
      [43.6652, -79.3952],
      [43.6652, -79.3712],
      [43.6412, -79.3712],
    ],
    'etobicoke': [
      [43.5862159649061, -79.54002898689149],
      [43.6066031, -79.5575452],
      [43.6283813, -79.4762115],
      [43.5950535, -79.5015975],
    ],
    'scarborough': [
      [43.7611, -79.2698],
      [43.7851, -79.2698],
      [43.7851, -79.2458],
      [43.7611, -79.2458],
    ],
  };

  /// Forward Sortation Areas (the first three postal-code characters, upper
  /// case) that are inside the service area. A customer whose postal code
  /// starts with a prefix that is not listed here is told at booking that they
  /// are outside the service area.
  ///
  /// Replace the placeholder below with the real list, one prefix per entry,
  /// for example: 'M5A', 'M5V', 'M5T'.
  static const Set<String> allowedPostalPrefixes = {
    'M5V', // Placeholder - replace with the real service-area prefixes.
    'M8V',
  };

  /// Whether [postalCode] belongs to a serviced Forward Sortation Area.
  ///
  /// Spaces and letter case are ignored, so 'm5v 2t6', 'M5V2T6' and 'M5V 2T6'
  /// all resolve to the 'M5V' prefix.
  static bool isServicedPostalCode(String postalCode) {
    final normalized = postalCode.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (normalized.length < 3) return false;
    return allowedPostalPrefixes.contains(normalized.substring(0, 3));
  }
}

// ============================================================================
// APP DOWNLOADS
// ============================================================================

/// Where customers can get the mobile apps and the public website.
///
/// The web build hosted at `https://gta-gas.ca/booking/app/` shows the full app
/// on desktop screens and offers these links instead on phones. The static
/// phone page in `web/index.html` carries the same links, so keep the two in step
/// when a store listing changes.
abstract final class AppDownload {
  /// The public marketing site the app is served under.
  static const String websiteUrl = 'https://gta-gas.ca';

  /// The Android listing on Google Play.
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.gtagas.bserv';

  /// The iOS listing on the App Store.
  ///
  /// Left empty until the iOS app is published: the download screen hides the
  /// App Store button while this is empty rather than open a dead link.
  static const String appStoreUrl = '';
}
