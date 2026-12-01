/// Account deletion for the Privacy & security screen. Replaces the
/// deleteAccountData function.
///
/// Order: check recent sign-in -> delete every subcollection doc -> delete
/// the profile doc -> delete the Auth account -> clear local caches.
/// Every step is idempotent, so a failed run can be retried.
library;

import 'package:firebase_auth/firebase_auth.dart';

import '../config.dart';
import 'firestore_refs.dart';
import 'usda_client.dart';

/// Thrown when the user must sign in again before deleting their account.
class RecentLoginRequiredException implements Exception {
  @override
  String toString() => 'For your security, please sign in again, then delete your account.';
}

class AccountService {
  AccountService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  /// Permanently deletes all of the user's data and their account.
  /// Re-authenticate (e.g. reauthenticateWithCredential) right before calling.
  /// [onBeforeAuthDelete] runs after data deletion, e.g. to cancel reminders.
  Future<void> deleteAccount({Future<void> Function()? onBeforeAuthDelete}) async {
    final user = refs.auth.currentUser;
    if (user == null) throw NotSignedInException();

    // Firebase rejects user.delete() without a recent sign-in. Check first so
    // we never delete the data and then fail to delete the account.
    // auth_time in a fresh ID token reflects the latest (re-)authentication.
    final token = await user.getIdTokenResult(true);
    final authTime = token.authTime;
    if (authTime == null || DateTime.now().difference(authTime) > recentLoginWindow) {
      throw RecentLoginRequiredException();
    }

    for (final col in refs.allUserCollections()) {
      while (true) {
        final page = await col.limit(400).get();
        if (page.docs.isEmpty) break;
        final batch = refs.db.batch();
        for (final d in page.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    await refs.user().delete();

    if (onBeforeAuthDelete != null) await onBeforeAuthDelete();
    await UsdaClient.clearDeviceCache();

    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') throw RecentLoginRequiredException();
      rethrow;
    }
  }
}
