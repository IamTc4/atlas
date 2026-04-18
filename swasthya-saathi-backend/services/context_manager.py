"""
services/context_manager.py — Multi-turn conversation context manager
Stores session state in Firestore (with local dict fallback for offline).
"""

from datetime import datetime, timezone, timedelta
from typing import Optional
import logging

logger = logging.getLogger(__name__)

# Local in-memory fallback when Firestore is unavailable
_local_sessions: dict = {}
SESSION_TTL = timedelta(minutes=30)


class ContextManager:
    """
    Manages multi-turn conversation state for both PS11 (citizen) and PS9 (worker).
    Integrates with Firestore when available; falls back to in-memory dict.
    """

    # ── Question flow rules ───────────────────────────────────────────────
    # Defines which questions to skip based on existing context
    SKIP_RULES = {
        "pregnancy_weeks": lambda ctx: not ctx.get("collectedInfo", {}).get("isPregnant"),
        "lactation_status": lambda ctx: not ctx.get("collectedInfo", {}).get("isPostpartum"),
        "income_source": lambda ctx: ctx.get("collectedInfo", {}).get("incomeCategory") == "BPL",
        "disability_type": lambda ctx: not ctx.get("collectedInfo", {}).get("hasDisability"),
        "newborn_age": lambda ctx: not ctx.get("collectedInfo", {}).get("hasNewborn"),
    }

    # Ordered question flow for citizen mode (PS11)
    CITIZEN_QUESTION_FLOW = [
        ("name",             {"hi": "Aapka naam kya hai?",       "mr": "Tumcha nav kay aahe?",       "ta": "Ungal peyar enna?",           "en": "What is your name?"}),
        ("age",              {"hi": "Aapki umar kitni hai?",      "mr": "Tumchi vay kiti aahe?",       "ta": "Ungal vayadu enna?",          "en": "How old are you?"}),
        ("isPregnant",       {"hi": "Kya aap garbhvati hain?",    "mr": "Tumi garbhvati aahat ka?",    "ta": "Neenga karpam aa?",           "en": "Are you pregnant?"}),
        ("pregnancy_weeks",  {"hi": "Kitne maheene ki pregnancy hai?", "mr": "Kiti mahine garph aahe?", "ta": "Karpam ethanai maadam?",     "en": "How many months pregnant?"}),
        ("hasNewborn",       {"hi": "Kya aapka nawajanat hai?",   "mr": "Tumhala nawjaat aahe ka?",    "ta": "Kuzhanthai irukkira?",        "en": "Do you have a newborn?"}),
        ("incomeCategory",   {"hi": "Aap BPL card holder hain?",  "mr": "Tumhi BPL card holder aahat?","ta": "Neenga BPL aa?",             "en": "Are you a BPL card holder?"}),
        ("aadhaarAvailable", {"hi": "Aapka Aadhaar card hai?",    "mr": "Tumcha Aadhaar card aahe?",   "ta": "Aadhaar card irukkiratha?",   "en": "Do you have an Aadhaar card?"}),
        ("district",         {"hi": "Aap kaun se district mein hain?", "mr": "Tumhi konte jilhe aahat?", "ta": "Neenga ethu district?",    "en": "Which district are you in?"}),
    ]

    def get_context(self, session_id: str) -> dict:
        """Retrieve session context (Firestore → local fallback)."""
        try:
            from firebase_config import get_session_context
            ctx = get_session_context(session_id)
            if ctx:
                return ctx
        except Exception:
            pass

        # Local fallback
        entry = _local_sessions.get(session_id)
        if entry:
            if datetime.now(timezone.utc) - entry["ts"] < SESSION_TTL:
                return entry["context"]
        return self._empty_context()

    def update_context(self, session_id: str, updates: dict) -> None:
        """Merge updates into session context."""
        ctx = self.get_context(session_id)
        ctx.update(updates)

        # Try Firestore
        try:
            from firebase_config import update_session_context
            update_session_context(session_id, ctx)
        except Exception:
            pass

        # Always keep local copy
        _local_sessions[session_id] = {
            "context": ctx,
            "ts": datetime.now(timezone.utc),
        }

    def collect_info(self, session_id: str, key: str, value) -> None:
        """Store a piece of collected information."""
        ctx = self.get_context(session_id)
        collected = ctx.get("collectedInfo", {})
        collected[key] = value
        ctx["collectedInfo"] = collected
        self.update_context(session_id, ctx)

    def get_next_question(self, session_id: str, language: str = "hi") -> Optional[dict]:
        """
        Returns the next unanswered, relevant question for citizen flow.
        Returns None when all questions are answered.
        """
        ctx = self.get_context(session_id)
        collected = ctx.get("collectedInfo", {})

        for field, translations in self.CITIZEN_QUESTION_FLOW:
            if field in collected:
                continue  # Already answered

            # Check if this question should be skipped
            skip_fn = self.SKIP_RULES.get(field)
            if skip_fn and skip_fn(ctx):
                continue

            question_text = translations.get(language, translations["en"])
            return {
                "field": field,
                "text": question_text,
                "language": language,
            }

        return None  # All done

    def is_complete(self, session_id: str) -> bool:
        """Check if citizen info collection is complete."""
        return self.get_next_question(session_id) is None

    def get_citizen_profile(self, session_id: str) -> dict:
        """Extract the full citizen profile from context."""
        ctx = self.get_context(session_id)
        return ctx.get("collectedInfo", {})

    def set_state(self, session_id: str, state: str) -> None:
        self.update_context(session_id, {"currentState": state})

    def get_state(self, session_id: str) -> str:
        return self.get_context(session_id).get("currentState", "INITIAL")

    def reset(self, session_id: str) -> None:
        """Clear session context."""
        _local_sessions.pop(session_id, None)
        try:
            from firebase_config import update_session_context
            update_session_context(session_id, self._empty_context())
        except Exception:
            pass

    @staticmethod
    def _empty_context() -> dict:
        return {
            "currentState": "INITIAL",
            "collectedInfo": {},
            "skippedQuestions": [],
            "lastIntent": None,
        }


# Module-level singleton
context_manager = ContextManager()
