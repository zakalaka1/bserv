import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// The canonical key for a phone number: its digits only.
///
/// `416-555-0182`, `(416) 555-0182` and `4165550182` all map to the same
/// document, so a number is blocked however it happens to be formatted when it
/// was saved on a booking.
String phoneDigits(String phone) => phone.replaceAll(RegExp(r'\D'), '');

/// Whether [phone] can be blocked: the stored number is a North American
/// 10-digit one, which is the only key the app can build.
bool isBlockablePhone(String phone) => phoneDigits(phone).length == 10;

/// The phone numbers that must not book service, kept in an admin-only
/// collection. One document per number, keyed by its digits (see
/// [phoneDigits]), so the same customer is recognised across bookings.
abstract interface class BlockedPhoneRepository {
  /// The digits of every blocked number, live. Admin only; the rules refuse
  /// the query for everybody else.
  Stream<Set<String>> watchBlockedDigits();

  /// Blocks [phone] for future bookings (admin only).
  Future<void> blockPhone(String phone);

  /// Lifts the block on [phone] (admin only).
  Future<void> unblockPhone(String phone);

  /// Whether [phone] is currently on the block list.
  ///
  /// The booking form calls this before writing an appointment so a blocked
  /// number is refused with a friendly message. Any signed-in user may check a
  /// single number; the full list stays admin-only.
  Future<bool> isPhoneBlocked(String phone);
}

class FirebaseBlockedPhoneRepository implements BlockedPhoneRepository {
  FirebaseBlockedPhoneRepository(this._firestore, this._auth);

  static const _collection = 'blockedPhones';

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  @override
  Stream<Set<String>> watchBlockedDigits() {
    return _firestore
        .collection(_collection)
        .snapshots()
        .map((snapshot) => {for (final doc in snapshot.docs) doc.id});
  }

  @override
  Future<void> blockPhone(String phone) async {
    final user = _requireSignedIn();
    final digits = phoneDigits(phone);
    if (!isBlockablePhone(phone)) {
      throw ArgumentError.value(phone, 'phone', 'Expected 10 digits.');
    }

    await _firestore.doc('$_collection/$digits').set({
      // The formatted number is kept for the admin; the document id is what
      // the app matches bookings against.
      'phone': phone,
      'blockedAt': FieldValue.serverTimestamp(),
      'blockedBy': user.uid,
    });
  }

  @override
  Future<void> unblockPhone(String phone) async {
    _requireSignedIn();
    final digits = phoneDigits(phone);
    if (digits.isEmpty) return;

    await _firestore.doc('$_collection/$digits').delete();
  }

  @override
  Future<bool> isPhoneBlocked(String phone) async {
    final digits = phoneDigits(phone);
    // Only a 10-digit number can have a document in the block list.
    if (digits.length != 10) return false;

    final snapshot = await _firestore.doc('$_collection/$digits').get();
    return snapshot.exists;
  }

  User _requireSignedIn() {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('An authenticated admin is required to block phones.');
    }
    return user;
  }
}
