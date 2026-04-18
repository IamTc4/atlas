// lib/services/firebase_service.dart
// Firebase Firestore + Auth helper for the Flutter app
// Real-time session sync, patient records, and escalation push

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class FirebaseService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // ── Auth ──────────────────────────────────────────────────────────────────

  static User? get currentUser => _auth.currentUser;
  static String get uid => _auth.currentUser?.uid ?? 'anonymous';

  static Future<UserCredential?> signInAnonymously() async {
    try {
      return await _auth.signInAnonymously();
    } catch (e) {
      debugPrint('Firebase anonymous sign-in failed: $e');
      return null;
    }
  }

  static Future<void> signOut() async {
    await _auth.signOut();
  }

  // ── Sessions ──────────────────────────────────────────────────────────────

  /// Create a new conversation session document
  static Future<String?> createSession({
    required String channel, // 'APP', 'IVR', 'WHATSAPP'
    required String language,
  }) async {
    try {
      final ref = await _db.collection('sessions').add({
        'userId': uid,
        'channel': channel,
        'language': language,
        'startTime': FieldValue.serverTimestamp(),
        'context': {
          'currentState': 'INITIAL',
          'collectedInfo': {},
        },
        'emotionAnalysis': {
          'urgencyScore': 0.0,
          'stressLevel': 'LOW',
          'triggeredEmergency': false,
        },
        'conversationLog': [],
      });
      return ref.id;
    } catch (e) {
      debugPrint('createSession error: $e');
      return null;
    }
  }

  /// Stream real-time session updates
  static Stream<DocumentSnapshot<Map<String, dynamic>>> sessionStream(
      String sessionId) {
    return _db.collection('sessions').doc(sessionId).snapshots();
  }

  /// Append a conversation turn
  static Future<void> appendTurn(String sessionId, Map<String, dynamic> turn) async {
    try {
      await _db.collection('sessions').doc(sessionId).update({
        'conversationLog': FieldValue.arrayUnion([{
          ...turn,
          'timestamp': DateTime.now().toIso8601String(),
        }]),
      });
    } catch (e) {
      debugPrint('appendTurn error: $e');
    }
  }

  // ── Patient records (ABDM-compatible) ─────────────────────────────────────

  static Future<String?> savePatient(Map<String, dynamic> patientData) async {
    try {
      final ref = await _db.collection('patients').add({
        ...patientData,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      debugPrint('savePatient error: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getPatient(String patientId) async {
    try {
      final doc = await _db.collection('patients').doc(patientId).get();
      return doc.exists ? doc.data() : null;
    } catch (e) {
      debugPrint('getPatient error: $e');
      return null;
    }
  }

  /// Get all patients for current ANM worker
  static Future<List<Map<String, dynamic>>> myPatients() async {
    try {
      final snap = await _db
          .collection('patients')
          .where('createdBy', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();
      return snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
    } catch (e) {
      debugPrint('myPatients error: $e');
      return [];
    }
  }

  // ── CDSS Assessments ──────────────────────────────────────────────────────

  static Future<String?> saveAssessment({
    required String patientId,
    required Map<String, dynamic> vitals,
    required Map<String, dynamic> cdssResult,
  }) async {
    try {
      final ref = await _db.collection('cdss_assessments').add({
        'patientId': patientId,
        'workerId': uid,
        'vitals': vitals,
        'cdssResult': cdssResult,
        'riskLevel': cdssResult['risk_level'] ?? 'LOW',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      debugPrint('saveAssessment error: $e');
      return null;
    }
  }

  // ── Escalations ───────────────────────────────────────────────────────────

  /// Trigger an escalation (high-risk citizen → nearest ASHA/ANM)
  static Future<String?> triggerEscalation({
    required String sessionId,
    required String citizenName,
    required String location,
    required String transcript,
    required double urgencyScore,
    required String recommendedAction,
  }) async {
    try {
      final ref = await _db.collection('escalations').add({
        'sessionId': sessionId,
        'citizen_name': citizenName,
        'location': location,
        'transcript': transcript,
        'urgency_score': urgencyScore,
        'recommended_action': recommendedAction,
        'status': 'PENDING',
        'createdAt': FieldValue.serverTimestamp(),
        'channel': 'APP',
      });
      return ref.id;
    } catch (e) {
      debugPrint('triggerEscalation error: $e');
      return null;
    }
  }

  /// Stream escalations for current worker (for ASHA dashboard)
  static Stream<QuerySnapshot<Map<String, dynamic>>> escalationsStream() {
    return _db
        .collection('escalations')
        .where('status', isEqualTo: 'PENDING')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // ── Referral records ──────────────────────────────────────────────────────

  static Future<String?> saveReferral(Map<String, dynamic> referralData) async {
    try {
      final ref = await _db.collection('referrals').add({
        ...referralData,
        'issuedBy': uid,
        'issuedAt': FieldValue.serverTimestamp(),
        'status': 'ISSUED',
      });
      return ref.id;
    } catch (e) {
      debugPrint('saveReferral error: $e');
      return null;
    }
  }

  // ── Scheme eligibility cache ───────────────────────────────────────────────

  /// Cache schemes locally for offline use
  static Future<void> cacheSchemes(List<dynamic> schemes) async {
    try {
      final batch = _db.batch();
      for (final s in schemes) {
        final ref = _db.collection('schemes_cache').doc(s['id']);
        batch.set(ref, s as Map<String, dynamic>);
      }
      await batch.commit();
    } catch (e) {
      debugPrint('cacheSchemes error: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getCachedSchemes() async {
    try {
      final snap = await _db.collection('schemes_cache').get();
      return snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
    } catch (e) {
      return [];
    }
  }
}
