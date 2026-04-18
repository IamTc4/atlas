"""
firebase_config.py — Firebase Admin SDK initialization + Firestore helpers
Used by backend services that need to read/write Firebase Firestore.
"""

import json
import os
import logging
from typing import Optional, Any
from datetime import datetime, timezone

logger = logging.getLogger(__name__)

# ── Firebase initialization ───────────────────────────────────────────────────
# Try real Firebase first; fall back to a no-op stub for offline hack demos.

_db = None
_firebase_initialized = False


def _init_firebase():
    global _db, _firebase_initialized
    if _firebase_initialized:
        return

    try:
        import firebase_admin
        from firebase_admin import credentials, firestore

        # Option A: serviceAccountKey.json next to this file
        key_path = os.path.join(os.path.dirname(__file__), "serviceAccountKey.json")
        # Option B: env var with JSON string
        key_env = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON")

        if not firebase_admin._apps:
            if os.path.exists(key_path):
                cred = credentials.Certificate(key_path)
                firebase_admin.initialize_app(cred)
                logger.info("Firebase initialized from serviceAccountKey.json")
            elif key_env:
                cred = credentials.Certificate(json.loads(key_env))
                firebase_admin.initialize_app(cred)
                logger.info("Firebase initialized from env var")
            else:
                raise FileNotFoundError("No Firebase credentials found")

        _db = firestore.client()
        _firebase_initialized = True

    except Exception as e:
        logger.warning(f"Firebase unavailable ({e}). Using stub mode.")
        _db = None
        _firebase_initialized = True  # Don't retry


def get_db():
    """Return Firestore client (or None if unavailable)."""
    _init_firebase()
    return _db


# ── Generic helpers ──────────────────────────────────────────────────────────

def fs_set(collection: str, doc_id: str, data: dict) -> bool:
    """Set document in Firestore. Returns True on success."""
    db = get_db()
    if db is None:
        return False
    try:
        from firebase_admin import firestore as _fs
        db.collection(collection).document(doc_id).set({
            **data,
            "updatedAt": _fs.SERVER_TIMESTAMP,
        })
        return True
    except Exception as e:
        logger.error(f"fs_set error: {e}")
        return False


def fs_get(collection: str, doc_id: str) -> Optional[dict]:
    db = get_db()
    if db is None:
        return None
    try:
        doc = db.collection(collection).document(doc_id).get()
        return doc.to_dict() if doc.exists else None
    except Exception as e:
        logger.error(f"fs_get error: {e}")
        return None


def fs_add(collection: str, data: dict) -> Optional[str]:
    """Add new document and return its ID."""
    db = get_db()
    if db is None:
        return None
    try:
        from firebase_admin import firestore as _fs
        ref = db.collection(collection).add({
            **data,
            "createdAt": _fs.SERVER_TIMESTAMP,
        })
        # ref is (timestamp, DocumentReference) tuple
        return ref[1].id
    except Exception as e:
        logger.error(f"fs_add error: {e}")
        return None


def fs_update(collection: str, doc_id: str, data: dict) -> bool:
    db = get_db()
    if db is None:
        return False
    try:
        from firebase_admin import firestore as _fs
        db.collection(collection).document(doc_id).update({
            **data,
            "updatedAt": _fs.SERVER_TIMESTAMP,
        })
        return True
    except Exception as e:
        logger.error(f"fs_update error: {e}")
        return False


def fs_query(collection: str, filters: list) -> list:
    """filters = [(field, op, value), ...]"""
    db = get_db()
    if db is None:
        return []
    try:
        q = db.collection(collection)
        for field, op, value in filters:
            q = q.where(field, op, value)
        return [doc.to_dict() for doc in q.stream()]
    except Exception as e:
        logger.error(f"fs_query error: {e}")
        return []


# ── Session helpers ──────────────────────────────────────────────────────────

def create_session(session_id: str, user_id: str, channel: str) -> bool:
    return fs_set("sessions", session_id, {
        "sessionId": session_id,
        "userId": user_id,
        "channel": channel,
        "startTime": datetime.now(timezone.utc).isoformat(),
        "context": {
            "currentState": "INITIAL",
            "collectedInfo": {},
            "skippedQuestions": [],
            "lastIntent": None,
        },
        "emotionAnalysis": {
            "urgencyScore": 0.0,
            "stressLevel": "LOW",
            "triggeredEmergency": False,
        },
        "conversationLog": [],
    })


def get_session_context(session_id: str) -> dict:
    data = fs_get("sessions", session_id)
    if data is None:
        return {
            "currentState": "INITIAL",
            "collectedInfo": {},
            "skippedQuestions": [],
            "lastIntent": None,
        }
    return data.get("context", {})


def update_session_context(session_id: str, context: dict) -> bool:
    return fs_update("sessions", session_id, {"context": context})


def update_session_emotion(session_id: str, emotion_data: dict) -> bool:
    return fs_update("sessions", session_id, {"emotionAnalysis": emotion_data})


def append_conversation_turn(session_id: str, turn: dict) -> bool:
    db = get_db()
    if db is None:
        return True  # Stub: ignore
    try:
        from firebase_admin import firestore as _fs
        db.collection("sessions").document(session_id).update({
            "conversationLog": _fs.ArrayUnion([{
                **turn,
                "timestamp": datetime.now(timezone.utc).isoformat(),
            }])
        })
        return True
    except Exception as e:
        logger.error(f"append_turn error: {e}")
        return False


# ── Consent log ───────────────────────────────────────────────────────────────

def log_consent(user_id: str, action: str, purpose: str,
                resource: str = "", data_shared_with: list = None) -> bool:
    return bool(fs_add("consent_logs", {
        "userId": user_id,
        "action": action,
        "resourceAccessed": resource,
        "purpose": purpose,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "consentGiven": True,
        "consentType": "EXPLICIT",
        "dataSharedWith": data_shared_with or [],
        "encryptionStatus": "ENCRYPTED_AT_REST",
        "retentionPeriod": "90_days",
    }))
