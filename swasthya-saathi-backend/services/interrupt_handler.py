"""
services/interrupt_handler.py — Voice interrupt & barge-in detection
Handles users interrupting TTS playback mid-sentence, graceful mid-flow
re-routing, and smart "hold on" behaviour so the system never talks over pain.
"""

import logging
import time
from typing import Optional, Callable
from enum import Enum

logger = logging.getLogger(__name__)


class InterruptType(str, Enum):
    BARGE_IN       = "BARGE_IN"        # User starts talking during TTS
    EMERGENCY      = "EMERGENCY"       # Urgent keyword detected mid-flow
    CORRECTION     = "CORRECTION"      # "nahi nahi" / "galat" type
    HELP_REQUEST   = "HELP_REQUEST"    # "samajh nahi aaya" type
    CONFIRMATION   = "CONFIRMATION"    # "haan" / "theek hai"
    REPEAT_REQUEST = "REPEAT_REQUEST"  # "phir se bolna" / "dobara"
    TOPIC_CHANGE   = "TOPIC_CHANGE"    # Off-topic new query
    SILENCE        = "SILENCE"         # No response for >8s


# ── Intent patterns for interrupt classification ──────────────────────────────
_CORRECTIONS = ["nahi", "galat", "wrong", "nahin", "chuk", "illai", "illa"]
_REPEAT      = ["phir", "dobara", "ek baar", "again", "repeat", "meedan",
                "samajh nahi", "didn't understand", "parle pas"]
_HELP        = ["madad", "help", "samajh", "kaise", "how", "udhavi",
                "explain", "batao", "sikh"]
_CONFIRM     = ["haan", "ha", "yes", "theek", "sahi", "ok", "aam",
                "correct", "proceed"]
_EMERGENCY   = ["khoon", "dard", "emergency", "ambulance", "bachao",
                "bleeding", "help", "pain", "avasaram", "irattam"]


class InterruptHandler:
    """
    Detects the type of interrupt from a user utterance and decides
    the system's response action.
    """

    def classify(self, transcript: str, emotion_score: float = 0.0) -> dict:
        """
        Classify what kind of interrupt this is and recommend the action.

        Returns:
            {
               "interrupt_type": InterruptType,
               "action": str,
               "should_stop_tts": bool,
               "response_hint": str,
               "priority": int (1=highest)
            }
        """
        t = transcript.strip().lower()

        # Emergency overrides everything
        if emotion_score >= 0.70 or any(kw in t for kw in _EMERGENCY):
            return self._make(InterruptType.EMERGENCY, priority=1,
                              action="ESCALATE_EMERGENCY",
                              response_hint="Aapko medical help chahiye. 108 par call kar raha hoon.",
                              stop_tts=True)

        # Correction
        if any(kw in t for kw in _CORRECTIONS):
            return self._make(InterruptType.CORRECTION, priority=2,
                              action="RESTART_CURRENT_STEP",
                              response_hint="Maafi chahta hoon. Ek baar phir poochh raha hoon.",
                              stop_tts=True)

        # Repeat request
        if any(kw in t for kw in _REPEAT):
            return self._make(InterruptType.REPEAT_REQUEST, priority=3,
                              action="REPEAT_LAST_UTTERANCE",
                              response_hint=None,  # Repeat previous TTS
                              stop_tts=True)

        # Help request
        if any(kw in t for kw in _HELP):
            return self._make(InterruptType.HELP_REQUEST, priority=4,
                              action="EXPLAIN_CURRENT_STEP",
                              response_hint="Main aapki madad karunga. Yeh simple hai.",
                              stop_tts=True)

        # Confirmation
        if any(kw in t for kw in _CONFIRM) and len(t.split()) <= 4:
            return self._make(InterruptType.CONFIRMATION, priority=5,
                              action="PROCEED_NEXT_STEP",
                              response_hint=None,
                              stop_tts=False)

        # Silence
        if not t or t in [".", "...", ""]:
            return self._make(InterruptType.SILENCE, priority=6,
                              action="PROMPT_USER",
                              response_hint="Kya aap mujhe sun sakte hain?",
                              stop_tts=False)

        # Generic barge-in: user is talking
        return self._make(InterruptType.BARGE_IN, priority=5,
                          action="PROCESS_NEW_INPUT",
                          response_hint=None,
                          stop_tts=True)

    @staticmethod
    def _make(interrupt_type: InterruptType, priority: int,
              action: str, response_hint: Optional[str],
              stop_tts: bool) -> dict:
        return {
            "interrupt_type": interrupt_type.value,
            "action": action,
            "should_stop_tts": stop_tts,
            "response_hint": response_hint,
            "priority": priority,
        }

    def handle(
        self,
        session_id: str,
        transcript: str,
        emotion_score: float = 0.0,
        on_stop_tts: Optional[Callable] = None,
        on_escalate: Optional[Callable] = None,
    ) -> dict:
        """
        Full interrupt handling pipeline.
        Calls callbacks if provided (for real-time voice systems).
        """
        result = self.classify(transcript, emotion_score)

        if result["should_stop_tts"] and on_stop_tts:
            on_stop_tts()

        if result["action"] == "ESCALATE_EMERGENCY" and on_escalate:
            on_escalate(session_id)

        # Log to Firestore
        try:
            from firebase_config import append_conversation_turn
            append_conversation_turn(session_id, {
                "type": "interrupt",
                "transcript": transcript,
                "interruptType": result["interrupt_type"],
                "action": result["action"],
            })
        except Exception:
            pass

        logger.info(
            f"Interrupt [{result['interrupt_type']}] session={session_id} "
            f"action={result['action']}"
        )
        return result


# ── Silence detector ────────────────────────────────────────────────────────

class SilenceDetector:
    """
    Simple timer-based silence detection for voice sessions.
    In a real system this hooks into the WebSocket audio stream.
    """
    SILENCE_TIMEOUT = 8.0  # seconds

    def __init__(self):
        self._last_speech: dict = {}

    def reset(self, session_id: str):
        self._last_speech[session_id] = time.time()

    def is_silent(self, session_id: str) -> bool:
        last = self._last_speech.get(session_id, time.time())
        return (time.time() - last) > self.SILENCE_TIMEOUT


# Module-level singletons
interrupt_handler = InterruptHandler()
silence_detector = SilenceDetector()
