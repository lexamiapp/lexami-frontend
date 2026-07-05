import 'package:cloud_firestore/cloud_firestore.dart';
import 'config_service.dart';

/// Tracks and enforces per-user daily AI call quotas.
///
/// Firestore path: users/{uid}/quota/{YYYY-MM-DD}
///   → { count: N, limit: 10, updatedAt: Timestamp }
class QuotaService {
  final FirebaseFirestore _db;

  QuotaService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  String _today() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  DocumentReference _quotaRef(String uid) =>
      _db.collection('users').doc(uid).collection('quota').doc(_today());

  /// Atomically checks quota and consumes one call in a single Firestore
  /// transaction, eliminating the race condition between a separate read and
  /// write. Returns true if the call was allowed and recorded, false if the
  /// user is over quota.
  Future<bool> checkAndConsume(String uid) async {
    bool allowed = false;
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(_quotaRef(uid));
        final count = snap.exists
            ? (snap.data() as Map<String, dynamic>)['count'] as int? ?? 0
            : 0;
        if (count < ConfigService.dailyAiQuota) {
          tx.set(
            _quotaRef(uid),
            {
              'count': count + 1,
              'limit': ConfigService.dailyAiQuota,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
          allowed = true;
        }
      });
    } catch (_) {
      // Fail open — don't block the user if Firestore is unreachable
      return true;
    }
    return allowed;
  }

  /// Returns how many AI calls the user has made today.
  Future<int> getTodayUsage(String uid) async {
    try {
      final snap = await _quotaRef(uid).get();
      if (!snap.exists) return 0;
      return (snap.data() as Map<String, dynamic>)['count'] as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Returns remaining calls for today.
  Future<QuotaStatus> getStatus(String uid) async {
    final used = await getTodayUsage(uid);
    final limit = ConfigService.dailyAiQuota;
    return QuotaStatus(used: used, limit: limit);
  }
}

class QuotaStatus {
  final int used;
  final int limit;

  const QuotaStatus({required this.used, required this.limit});

  int get remaining => (limit - used).clamp(0, limit);
  bool get isExceeded => used >= limit;

  String get summaryText => '$used/$limit AI analyses used today';

  double get fractionUsed => limit > 0 ? used / limit : 1.0;
}
