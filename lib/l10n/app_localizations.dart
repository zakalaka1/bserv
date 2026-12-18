import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Book Service'**
  String get appTitle;

  /// No description provided for @announcements.
  ///
  /// In en, this message translates to:
  /// **'Notices'**
  String get announcements;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @pricing.
  ///
  /// In en, this message translates to:
  /// **'Pricing'**
  String get pricing;

  /// No description provided for @pricingNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Pricing information will be posted here.'**
  String get pricingNotAvailable;

  /// No description provided for @updateNotesAndPricing.
  ///
  /// In en, this message translates to:
  /// **'Update Notes and Pricing'**
  String get updateNotesAndPricing;

  /// No description provided for @notesHint.
  ///
  /// In en, this message translates to:
  /// **'Add notes for customers'**
  String get notesHint;

  /// No description provided for @pricingHint.
  ///
  /// In en, this message translates to:
  /// **'Add pricing information for customers'**
  String get pricingHint;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get saving;

  /// No description provided for @contentRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter content before saving.'**
  String get contentRequired;

  /// No description provided for @contentSaved.
  ///
  /// In en, this message translates to:
  /// **'Notes and pricing saved.'**
  String get contentSaved;

  /// No description provided for @contentSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save Notes and Pricing. Please try again.'**
  String get contentSaveFailed;

  /// No description provided for @workNotes.
  ///
  /// In en, this message translates to:
  /// **'Work notes'**
  String get workNotes;

  /// No description provided for @workNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Add work notes'**
  String get workNotesHint;

  /// No description provided for @workNotesSaved.
  ///
  /// In en, this message translates to:
  /// **'Work notes saved.'**
  String get workNotesSaved;

  /// No description provided for @workNotesSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save work notes. Please try again.'**
  String get workNotesSaveFailed;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @nextAppointment.
  ///
  /// In en, this message translates to:
  /// **'Next appointment'**
  String get nextAppointment;

  /// No description provided for @signInToSeeNextAppointment.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see your next appointment.'**
  String get signInToSeeNextAppointment;

  /// No description provided for @noNextAppointment.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have any appointments yet.'**
  String get noNextAppointment;

  /// No description provided for @previousAppointments.
  ///
  /// In en, this message translates to:
  /// **'Previous appointments'**
  String get previousAppointments;

  /// No description provided for @nextAppointmentLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load your next appointment. Please try again.'**
  String get nextAppointmentLoadFailed;

  /// No description provided for @appointmentDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get appointmentDateLabel;

  /// No description provided for @appointmentTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get appointmentTimeLabel;

  /// No description provided for @appointmentStatusScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get appointmentStatusScheduled;

  /// No description provided for @appointmentStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get appointmentStatusCancelled;

  /// No description provided for @appointmentStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get appointmentStatusCompleted;

  /// No description provided for @appointmentPhotoStored.
  ///
  /// In en, this message translates to:
  /// **'Photo provided with this booking and securely stored.'**
  String get appointmentPhotoStored;

  /// No description provided for @noAppointmentPhoto.
  ///
  /// In en, this message translates to:
  /// **'No photo was provided with this booking.'**
  String get noAppointmentPhoto;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get login;

  /// No description provided for @moreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moreOptions;

  /// No description provided for @switchToLeftHandedLayout.
  ///
  /// In en, this message translates to:
  /// **'Switch to left-handed layout'**
  String get switchToLeftHandedLayout;

  /// No description provided for @switchToRightHandedLayout.
  ///
  /// In en, this message translates to:
  /// **'Switch to right-handed layout'**
  String get switchToRightHandedLayout;

  /// No description provided for @switchToDarkTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark theme'**
  String get switchToDarkTheme;

  /// No description provided for @switchToLightTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch to light theme'**
  String get switchToLightTheme;

  /// No description provided for @adminLoginMenu.
  ///
  /// In en, this message translates to:
  /// **'Admin Login'**
  String get adminLoginMenu;

  /// No description provided for @adminLogoutMenu.
  ///
  /// In en, this message translates to:
  /// **'Admin Logout'**
  String get adminLogoutMenu;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @reviewBookings.
  ///
  /// In en, this message translates to:
  /// **'Review bookings'**
  String get reviewBookings;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @bookingDetails.
  ///
  /// In en, this message translates to:
  /// **'Booking details'**
  String get bookingDetails;

  /// No description provided for @blockOff.
  ///
  /// In en, this message translates to:
  /// **'Block-off'**
  String get blockOff;

  /// No description provided for @blockOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Block off time'**
  String get blockOffTitle;

  /// No description provided for @selectDateToBlock.
  ///
  /// In en, this message translates to:
  /// **'Select a date before choosing times to block.'**
  String get selectDateToBlock;

  /// No description provided for @selectTimeSlotsToBlock.
  ///
  /// In en, this message translates to:
  /// **'Select time slots to block'**
  String get selectTimeSlotsToBlock;

  /// No description provided for @blockedOffStatus.
  ///
  /// In en, this message translates to:
  /// **'Blocked off'**
  String get blockedOffStatus;

  /// No description provided for @blockOffSaved.
  ///
  /// In en, this message translates to:
  /// **'Blocked-off times saved.'**
  String get blockOffSaved;

  /// No description provided for @blockOffSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the blocked-off times. Try again.'**
  String get blockOffSaveFailed;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @previousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get previousDay;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nextDay;

  /// No description provided for @markCompleted.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get markCompleted;

  /// No description provided for @markScheduled.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get markScheduled;

  /// No description provided for @markCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get markCancelled;

  /// No description provided for @statusUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the appointment status. Try again.'**
  String get statusUpdateFailed;

  /// No description provided for @sendReminders.
  ///
  /// In en, this message translates to:
  /// **'Send maintenance reminders'**
  String get sendReminders;

  /// No description provided for @stopReminders.
  ///
  /// In en, this message translates to:
  /// **'Stop maintenance reminders'**
  String get stopReminders;

  /// No description provided for @serviceTypeUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the service type. Try again.'**
  String get serviceTypeUpdateFailed;

  /// No description provided for @cancelAppointment.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelAppointment;

  /// No description provided for @cancelAppointmentPrompt.
  ///
  /// In en, this message translates to:
  /// **'Are you sure?'**
  String get cancelAppointmentPrompt;

  /// No description provided for @cancelAppointmentMessage.
  ///
  /// In en, this message translates to:
  /// **'This will cancel your appointment and free the time slot for another customer.'**
  String get cancelAppointmentMessage;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @appointmentCancelled.
  ///
  /// In en, this message translates to:
  /// **'Your appointment was cancelled.'**
  String get appointmentCancelled;

  /// No description provided for @appointmentCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel your appointment. Please try again.'**
  String get appointmentCancelFailed;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @appointmentUpdated.
  ///
  /// In en, this message translates to:
  /// **'Appointment updated.'**
  String get appointmentUpdated;

  /// No description provided for @appointmentUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update your appointment. Please try again.'**
  String get appointmentUpdateFailed;

  /// No description provided for @reviewDetailsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this day\'s bookings. Try again.'**
  String get reviewDetailsLoadFailed;

  /// No description provided for @addComment.
  ///
  /// In en, this message translates to:
  /// **'Add comment'**
  String get addComment;

  /// No description provided for @editComment.
  ///
  /// In en, this message translates to:
  /// **'Edit comment'**
  String get editComment;

  /// No description provided for @commentHint.
  ///
  /// In en, this message translates to:
  /// **'Add a note about this appointment'**
  String get commentHint;

  /// No description provided for @commentSaved.
  ///
  /// In en, this message translates to:
  /// **'Comment saved.'**
  String get commentSaved;

  /// No description provided for @commentSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the comment. Please try again.'**
  String get commentSaveFailed;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @eula.
  ///
  /// In en, this message translates to:
  /// **'EULA'**
  String get eula;

  /// No description provided for @eulaLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the End User License Agreement. Please try again.'**
  String get eulaLoadFailed;

  /// No description provided for @info.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get info;

  /// No description provided for @infoCompanyPresence.
  ///
  /// In en, this message translates to:
  /// **'This app is part of the company\'s electronic presence. For ways to connect and for information on the equipment and services we offer, please visit'**
  String get infoCompanyPresence;

  /// No description provided for @infoPleaseNote.
  ///
  /// In en, this message translates to:
  /// **'Please note the following:'**
  String get infoPleaseNote;

  /// No description provided for @infoBookingLead.
  ///
  /// In en, this message translates to:
  /// **'The earliest day available for booking is {minimumLeadDays} days from today. This allows for appropriate planning and information gathering on our side.'**
  String infoBookingLead(int minimumLeadDays);

  /// No description provided for @infoCancellation.
  ///
  /// In en, this message translates to:
  /// **'You can cancel your own appointment no later than {cancellationLeadWorkdays} work days ahead of it. Please call us if you still need to cancel.'**
  String infoCancellation(int cancellationLeadWorkdays);

  /// No description provided for @infoLoginPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The sign-in you provide (for example, through Google or another provider) is used only to confirm that a real client is making the booking. We do not collect any of the information stored by your provider, including your email address.'**
  String get infoLoginPrivacy;

  /// No description provided for @infoPrivacyConfidentiality.
  ///
  /// In en, this message translates to:
  /// **'We are committed to protecting your privacy and keeping your personal information, your property information, and your private life confidential — except where the law requires otherwise.'**
  String get infoPrivacyConfidentiality;

  /// No description provided for @infoDataPrivacy.
  ///
  /// In en, this message translates to:
  /// **'We do not share or sell the details you provide in the booking to anyone. Your data is used only internally and is stored securely.'**
  String get infoDataPrivacy;

  /// No description provided for @infoMaintenance.
  ///
  /// In en, this message translates to:
  /// **'We may contact you about maintaining the system or appliance we serviced, following the schedule recommended for your equipment by the industry and its manufacturer. You can opt out of these reminders at any time on request.'**
  String get infoMaintenance;

  /// No description provided for @menuActionComingSoon.
  ///
  /// In en, this message translates to:
  /// **'{item} is not available yet.'**
  String menuActionComingSoon(String item);

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @selectServiceArea.
  ///
  /// In en, this message translates to:
  /// **'Select Service Area'**
  String get selectServiceArea;

  /// No description provided for @tapServiceArea.
  ///
  /// In en, this message translates to:
  /// **'Tap a highlighted area to continue.'**
  String get tapServiceArea;

  /// No description provided for @typeOfService.
  ///
  /// In en, this message translates to:
  /// **'Type of service'**
  String get typeOfService;

  /// No description provided for @serviceTypeNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get serviceTypeNotSet;

  /// No description provided for @continueBooking.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueBooking;

  /// No description provided for @chooseAppointmentDateAndTime.
  ///
  /// In en, this message translates to:
  /// **'Choose appointment date and time'**
  String get chooseAppointmentDateAndTime;

  /// No description provided for @serviceAreaForBooking.
  ///
  /// In en, this message translates to:
  /// **'Service area: {area}'**
  String serviceAreaForBooking(String area);

  /// No description provided for @serviceTypeForBooking.
  ///
  /// In en, this message translates to:
  /// **'Type of service: {type}'**
  String serviceTypeForBooking(String type);

  /// No description provided for @changeServiceArea.
  ///
  /// In en, this message translates to:
  /// **'Change service area'**
  String get changeServiceArea;

  /// No description provided for @timeSlotMorning.
  ///
  /// In en, this message translates to:
  /// **'9 am - 11 am'**
  String get timeSlotMorning;

  /// No description provided for @timeSlotMidday.
  ///
  /// In en, this message translates to:
  /// **'11 am - 1 pm'**
  String get timeSlotMidday;

  /// No description provided for @timeSlotAfternoon.
  ///
  /// In en, this message translates to:
  /// **'1 pm - 3 pm'**
  String get timeSlotAfternoon;

  /// No description provided for @timeSlotEvening.
  ///
  /// In en, this message translates to:
  /// **'3 pm - 5 pm'**
  String get timeSlotEvening;

  /// No description provided for @selectDateForTimes.
  ///
  /// In en, this message translates to:
  /// **'Select a date to check this time.'**
  String get selectDateForTimes;

  /// No description provided for @timeSlotUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable for this date'**
  String get timeSlotUnavailable;

  /// No description provided for @timeSlotBookedByCustomer.
  ///
  /// In en, this message translates to:
  /// **'Already booked by a customer'**
  String get timeSlotBookedByCustomer;

  /// No description provided for @bookingSlotSelected.
  ///
  /// In en, this message translates to:
  /// **'You selected {date} at {time}.'**
  String bookingSlotSelected(String date, String time);

  /// No description provided for @customerDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter contact information'**
  String get customerDetailsTitle;

  /// No description provided for @appointmentSummary.
  ///
  /// In en, this message translates to:
  /// **'Appointment'**
  String get appointmentSummary;

  /// No description provided for @customerName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get customerName;

  /// No description provided for @followUpPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Follow-up phone (required)'**
  String get followUpPhoneRequired;

  /// No description provided for @phoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a follow-up phone number.'**
  String get phoneRequired;

  /// No description provided for @phoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use 9999999999, 999-999-9999, or 999-9999999 format.'**
  String get phoneInvalid;

  /// No description provided for @phoneNumberNotDialed.
  ///
  /// In en, this message translates to:
  /// **'This device cannot open the dialer. The phone number was copied instead.'**
  String get phoneNumberNotDialed;

  /// No description provided for @blockPhone.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get blockPhone;

  /// No description provided for @unblockPhone.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get unblockPhone;

  /// No description provided for @blockPhoneFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the blocked number. Please try again.'**
  String get blockPhoneFailed;

  /// No description provided for @numberAndStreet.
  ///
  /// In en, this message translates to:
  /// **'Number and street'**
  String get numberAndStreet;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @postalCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Postal code (required)'**
  String get postalCodeRequired;

  /// No description provided for @postalCodeRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Enter a postal code.'**
  String get postalCodeRequiredError;

  /// No description provided for @postalCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use A9A9A9 or A9A 9A9 postal-code format.'**
  String get postalCodeInvalid;

  /// No description provided for @postalCodeOutsideServiceArea.
  ///
  /// In en, this message translates to:
  /// **'This postal code is outside our service area.'**
  String get postalCodeOutsideServiceArea;

  /// No description provided for @natureOfIssue.
  ///
  /// In en, this message translates to:
  /// **'Nature of the issue'**
  String get natureOfIssue;

  /// No description provided for @addPhotoAttachment.
  ///
  /// In en, this message translates to:
  /// **'Add photo attachment'**
  String get addPhotoAttachment;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get removePhoto;

  /// No description provided for @photoPickerFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open photo attachments. Please try again.'**
  String get photoPickerFailed;

  /// No description provided for @detailsReadyForReview.
  ///
  /// In en, this message translates to:
  /// **'Details are ready for review.'**
  String get detailsReadyForReview;

  /// No description provided for @bookedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Appointment Booked'**
  String get bookedSuccessfully;

  /// No description provided for @bookingSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your appointment. Please try again.'**
  String get bookingSaveFailed;

  /// No description provided for @bookingBlockedPhone.
  ///
  /// In en, this message translates to:
  /// **'We are unable to book an appointment at this time. Please try again later.'**
  String get bookingBlockedPhone;

  /// No description provided for @bookingLimitScheduledReached.
  ///
  /// In en, this message translates to:
  /// **'You can only hold {count} scheduled appointments at a time. Cancel or complete one to book again.'**
  String bookingLimitScheduledReached(int count);

  /// No description provided for @bookingLimitPerYearReached.
  ///
  /// In en, this message translates to:
  /// **'You have reached this year\'s limit of {count} appointments.'**
  String bookingLimitPerYearReached(int count);

  /// No description provided for @savingBooking.
  ///
  /// In en, this message translates to:
  /// **'Saving appointment…'**
  String get savingBooking;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @bookingDateTime.
  ///
  /// In en, this message translates to:
  /// **'{date} · {time}'**
  String bookingDateTime(String date, String time);

  /// No description provided for @signInToContinue.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue'**
  String get signInToContinue;

  /// No description provided for @providerSignInOnly.
  ///
  /// In en, this message translates to:
  /// **'Use a provider account to continue.'**
  String get providerSignInOnly;

  /// No description provided for @providerDataPrivacy.
  ///
  /// In en, this message translates to:
  /// **'We only use the information needed to sign you in; we don\'t access or store the rest of your provider account.'**
  String get providerDataPrivacy;

  /// No description provided for @loginWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get loginWithGoogle;

  /// No description provided for @loginWithApple.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple'**
  String get loginWithApple;

  /// No description provided for @loginWithFacebook.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Facebook'**
  String get loginWithFacebook;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @signedIn.
  ///
  /// In en, this message translates to:
  /// **'You are signed in'**
  String get signedIn;

  /// No description provided for @accountReady.
  ///
  /// In en, this message translates to:
  /// **'Your account is ready to continue.'**
  String get accountReady;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get signingIn;

  /// No description provided for @adminSignInPrompt.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your administrator account.'**
  String get adminSignInPrompt;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address.'**
  String get emailRequired;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get passwordRequired;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @adminSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to sign in with these credentials.'**
  String get adminSignInFailed;

  /// No description provided for @adminInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Email or password is incorrect. Check the Authentication Emulator account and try again.'**
  String get adminInvalidCredentials;

  /// No description provided for @adminConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the Authentication Emulator. Check that demo-bserv is running and try again.'**
  String get adminConnectionFailed;

  /// No description provided for @adminTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many sign-in attempts. Wait a moment and try again.'**
  String get adminTooManyAttempts;

  /// No description provided for @adminAccessRequired.
  ///
  /// In en, this message translates to:
  /// **'This account is not an administrator account.'**
  String get adminAccessRequired;

  /// No description provided for @signInFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not sign you in. Please try again.'**
  String get signInFailed;

  /// No description provided for @mapAttribution.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get mapAttribution;

  /// No description provided for @announcementDate.
  ///
  /// In en, this message translates to:
  /// **'2026-10-02'**
  String get announcementDate;

  /// No description provided for @announcementHeading.
  ///
  /// In en, this message translates to:
  /// **'Service update'**
  String get announcementHeading;

  /// No description provided for @announcementMessage.
  ///
  /// In en, this message translates to:
  /// **'We are updating our service schedule. Please check here for the latest availability.'**
  String get announcementMessage;

  /// No description provided for @maintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get maintenance;

  /// No description provided for @maintenanceEmpty.
  ///
  /// In en, this message translates to:
  /// **'No maintenance reminders are due in the next {days} {days, plural, =1{day} other{days}}.'**
  String maintenanceEmpty(int days);

  /// No description provided for @maintenanceLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the maintenance reminders. Try again.'**
  String get maintenanceLoadFailed;

  /// No description provided for @maintenanceGenerateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the reminders for this window. Try again.'**
  String get maintenanceGenerateFailed;

  /// No description provided for @maintenanceDueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String maintenanceDueOn(String date);

  /// No description provided for @maintenanceOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get maintenanceOverdue;

  /// No description provided for @maintenanceOverdueSince.
  ///
  /// In en, this message translates to:
  /// **'Overdue since {date}'**
  String maintenanceOverdueSince(String date);

  /// No description provided for @maintenanceForCustomer.
  ///
  /// In en, this message translates to:
  /// **'{name} · {phone}'**
  String maintenanceForCustomer(String name, String phone);

  /// No description provided for @maintenanceSendSms.
  ///
  /// In en, this message translates to:
  /// **'Send SMS'**
  String get maintenanceSendSms;

  /// No description provided for @maintenanceSmsOpened.
  ///
  /// In en, this message translates to:
  /// **'The Messages app opened with the reminder filled in.'**
  String get maintenanceSmsOpened;

  /// No description provided for @maintenanceSmsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This device could not open the Messages app.'**
  String get maintenanceSmsUnavailable;

  /// No description provided for @maintenanceEditMessage.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get maintenanceEditMessage;

  /// No description provided for @maintenanceMessage.
  ///
  /// In en, this message translates to:
  /// **'Maintenance message'**
  String get maintenanceMessage;

  /// No description provided for @maintenanceMessageSaved.
  ///
  /// In en, this message translates to:
  /// **'Message saved.'**
  String get maintenanceMessageSaved;

  /// No description provided for @maintenanceActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the reminder. Try again.'**
  String get maintenanceActionFailed;

  /// No description provided for @maintenanceSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get maintenanceSkip;

  /// No description provided for @maintenanceSkipped.
  ///
  /// In en, this message translates to:
  /// **'Reminder skipped until its next date.'**
  String get maintenanceSkipped;

  /// No description provided for @maintenanceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get maintenanceStop;

  /// No description provided for @maintenanceStopPrompt.
  ///
  /// In en, this message translates to:
  /// **'Stop these reminders for this customer? No further maintenance reminders will be created for this service.'**
  String get maintenanceStopPrompt;

  /// No description provided for @maintenanceStopped.
  ///
  /// In en, this message translates to:
  /// **'Reminders stopped for this service.'**
  String get maintenanceStopped;

  /// No description provided for @todo.
  ///
  /// In en, this message translates to:
  /// **'To-do'**
  String get todo;

  /// No description provided for @todoHint.
  ///
  /// In en, this message translates to:
  /// **'Type a to-do item'**
  String get todoHint;

  /// No description provided for @todoRemoveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove item'**
  String get todoRemoveTooltip;

  /// No description provided for @todoSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the to-do item. Try again.'**
  String get todoSaveFailed;

  /// No description provided for @todoRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove the to-do item. Try again.'**
  String get todoRemoveFailed;

  /// No description provided for @todoToggleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the to-do item. Try again.'**
  String get todoToggleFailed;

  /// No description provided for @todoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the to-do items. Try again.'**
  String get todoLoadFailed;

  /// No description provided for @loginComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Sign in will be available soon.'**
  String get loginComingSoon;

  /// No description provided for @downloadAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Get the GTA Gas app'**
  String get downloadAppTitle;

  /// No description provided for @downloadAppBody.
  ///
  /// In en, this message translates to:
  /// **'Booking works best in the mobile app. Download it to book, manage and track your appointments.'**
  String get downloadAppBody;

  /// No description provided for @downloadAppAndroid.
  ///
  /// In en, this message translates to:
  /// **'Get it on Google Play'**
  String get downloadAppAndroid;

  /// No description provided for @downloadAppIos.
  ///
  /// In en, this message translates to:
  /// **'Download on the App Store'**
  String get downloadAppIos;

  /// No description provided for @downloadAppContinueOnWeb.
  ///
  /// In en, this message translates to:
  /// **'Continue on this site'**
  String get downloadAppContinueOnWeb;

  /// No description provided for @downloadAppUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not open the store. Try again.'**
  String get downloadAppUnavailable;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
