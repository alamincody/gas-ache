import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'models.dart';

/// Admin-only actions. The server re-checks the admin claim on every call;
/// hiding the screens in the app is only a convenience, not the protection.
class AdminService {
  AdminService(this._functions, this._auth);
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  /// Signs in with an email account that has the `admin` custom claim.
  /// Returns false (and signs back out) when the account is not an admin.
  Future<bool> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    final token = await _auth.currentUser?.getIdTokenResult(true);
    final isAdmin = token?.claims?['admin'] == true;
    if (!isAdmin) await signOut();
    return isAdmin;
  }

  /// Returns to an anonymous session so reporting keeps working.
  Future<void> signOut() async {
    await _auth.signOut();
    await _auth.signInAnonymously();
  }

  Future<String> publishNotice({
    required NoticeSource source,
    required Utility utility,
    required List<String> areaIds,
    required DateTime startsAt,
    required DateTime endsAt,
    required String summaryBn,
    required String summaryEn,
    required String sourceUrl,
  }) async {
    final result = await _functions.httpsCallable('publishNotice').call<Object?>({
      'provider': source.name,
      'utility': utility.name,
      'areaIds': areaIds,
      'startsAtMs': startsAt.millisecondsSinceEpoch,
      'endsAtMs': endsAt.millisecondsSinceEpoch,
      'summaryBn': summaryBn.trim(),
      'summaryEn': summaryEn.trim(),
      'sourceUrl': sourceUrl.trim(),
    });
    final data = result.data;
    return data is Map && data['id'] is String ? data['id'] as String : '';
  }

  Future<void> deleteNotice(String id) => _functions.httpsCallable('deleteNotice').call<Object?>({'id': id});
}

/// Stream of "is the signed-in user an admin?".
Stream<bool> adminClaimStream(FirebaseAuth auth) => auth.idTokenChanges().asyncMap((user) async {
      if (user == null || user.isAnonymous) return false;
      try {
        final token = await user.getIdTokenResult();
        return token.claims?['admin'] == true;
      } catch (_) {
        return false;
      }
    });
