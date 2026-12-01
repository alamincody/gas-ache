import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'models.dart';

sealed class ReportOutcome {
  const ReportOutcome();
}

class ReportSuccess extends ReportOutcome {
  const ReportSuccess(this.status);
  final UtilityStatus status;
}

class ReportCooldown extends ReportOutcome {
  const ReportCooldown(this.wait);
  final Duration wait;
}

enum ReportFailureKind { offline, verify, notSignedIn, generic }

class ReportFailure extends ReportOutcome {
  const ReportFailure(this.kind);
  final ReportFailureKind kind;
}

abstract class ReportService {
  Future<ReportOutcome> submit({required String areaId, required Utility utility, required ReportState state});
}

/// Maps a callable error code to an outcome. Pure, so it is unit-tested.
ReportOutcome outcomeForError(String code, Object? details) {
  switch (code) {
    case 'resource-exhausted':
      var seconds = 600;
      if (details is Map) {
        final v = details['retryAfterSec'];
        if (v is int && v > 0 && v <= 3600) seconds = v;
      }
      return ReportCooldown(Duration(seconds: seconds));
    case 'unavailable':
    case 'deadline-exceeded':
      return const ReportFailure(ReportFailureKind.offline);
    case 'unauthenticated':
      // Missing user or a failed App Check token both arrive as unauthenticated.
      return const ReportFailure(ReportFailureKind.verify);
    case 'permission-denied':
    case 'failed-precondition':
      return const ReportFailure(ReportFailureKind.verify);
    default:
      return const ReportFailure(ReportFailureKind.generic);
  }
}

/// Parses the callable's success payload.
UtilityStatus parseReportResult(Object? data) {
  if (data is! Map) return UtilityStatus.empty;
  final ms = data['lastReportAtMs'];
  final c = data['confirmations'];
  final r = data['reporters'];
  return UtilityStatus(
    state: ReportState.parse(data['state']),
    confirmations: c is int ? c : 0,
    reporters: r is int ? r : 0,
    confirmed: data['confirmed'] == true,
    lastReportAt: ms is int ? DateTime.fromMillisecondsSinceEpoch(ms) : null,
  );
}

class FunctionsReportService implements ReportService {
  FunctionsReportService(this._functions, this._auth);
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  static const _timeout = Duration(seconds: 20);

  @override
  Future<ReportOutcome> submit({required String areaId, required Utility utility, required ReportState state}) async {
    if (!utility.states.contains(state)) return const ReportFailure(ReportFailureKind.generic);
    try {
      if (_auth.currentUser == null) {
        await _auth.signInAnonymously().timeout(_timeout);
      }
      final callable = _functions.httpsCallable('submitReport', options: HttpsCallableOptions(timeout: _timeout));
      final result = await callable.call<Object?>({'areaId': areaId, 'utility': utility.name, 'state': state.name});
      return ReportSuccess(parseReportResult(result.data));
    } on FirebaseFunctionsException catch (e) {
      return outcomeForError(e.code, e.details);
    } on FirebaseAuthException catch (e) {
      return e.code == 'network-request-failed'
          ? const ReportFailure(ReportFailureKind.offline)
          : const ReportFailure(ReportFailureKind.notSignedIn);
    } on TimeoutException {
      return const ReportFailure(ReportFailureKind.offline);
    } catch (_) {
      return const ReportFailure(ReportFailureKind.generic);
    }
  }
}
