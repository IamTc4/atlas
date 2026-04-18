"""
ivr/ivr_flow.py — Dynamic IVR conversation engine
Replaces the static state machine with an NLP-powered dynamic engine.
- Uses Firebase for memory/context
- Uses NLP to extract fields from natural speech
- Skips fields already known
- Gracefully handles emergencies and follow-ups
"""

import logging
from typing import Optional, Dict, Any

from services.nlp_service import parse_utterance
from swasthya_saathi_backend.firebase_config import (
    get_session_context,
    update_session_context,
    create_session,
    append_conversation_turn
)

logger = logging.getLogger(__name__)

class DynamicIVRFlow:
    """Dynamic conversation manager."""

    def __init__(self):
        # We define what constitutes a "complete profile" needed to match schemes
        self.required_fields = ["name", "age", "pregnant", "income_bpl", "district"]

    def _get_greeting(self, language: str) -> str:
        if language == "hi": return "Swasthya Saathi mein aapka swagat hai. Kripya apna naam aur umar bataein."
        if language == "mr": return "Swasthya Saathi madhe aple swagat aahe. Krupya tumcha nav ani vay sanga."
        if language == "ta": return "Swasthya Saathi-kku nalvaravu. Ungal peyar matrum vayathai sollungal."
        return "Welcome to Swasthya Saathi. Please tell me your name and age."

    def _get_emergency_prompt(self, language: str) -> str:
        if language == "hi": return "Aapko turant sahayata ki jarurat hai. Kripya 108 par call karein."
        if language == "mr": return "Tumhala tatkalik madad aahe. 108 var call kara."
        if language == "ta": return "Ungalukku udhavi thevai. 108 ir phone sollunga."
        return "You need urgent medical help. Please call 108 immediately."

    def process_turn(
        self, session_id: str, transcript: str, mode: str = "citizen"
    ) -> Dict[str, Any]:
        """
        1. Read session state from Firebase.
        2. Parse transcript with NLP.
        3. Merge old context + new entities.
        4. Determine next missing field or finalize.
        5. Return response prompt.
        """
        # 1. Load Firebase state
        context = get_session_context(session_id)
        if not context or context.get("currentState") == "INITIAL":
            # Very first turn - force a greeting if no transcript provided yet
            create_session(session_id, user_id="anonymous", channel="voice")
            context = {
                "currentState": "ACTIVE",
                "collectedInfo": {},
            }
            if not transcript.strip():
                return {
                    "prompt": self._get_greeting("hi"),
                    "done": False,
                    "new_state": "ACTIVE"
                }

        collected_info = context.get("collectedInfo", {})

        # 2. Extract Data using NLP Engine
        parse_result = parse_utterance(transcript, mode=mode)
        new_entities = parse_result.get("entities", {})
        language = parse_result.get("detected_language", "hi")
        
        # Determine emergency
        is_emergency = False
        from services.emotion_detector import EMERGENCY_KEYWORDS
        t_low = transcript.lower()
        if any(kw in t_low for kw in EMERGENCY_KEYWORDS) or parse_result.get("intent") == "emergency":
            is_emergency = True

        if is_emergency:
            return {
                "prompt": self._get_emergency_prompt(language),
                "done": True,
                "new_state": "EMERGENCY"
            }

        # 3. Merge contexts
        for k, v in new_entities.items():
            if v is not None:
                collected_info[k] = v

        # Dynamic specific logic: if pregnant=False, dont ask gestation.
        if collected_info.get("pregnant") is False:
            collected_info["weeks_gestation"] = 0

        # 4. What's missing?
        missing = []
        for req in self.required_fields:
            if req not in collected_info:
                missing.append(req)

        # 5. Decide next step
        if not missing:
            # We have everything! Move to MATCH_SCHEMES
            new_state = "DONE"
            if language == "hi": prompt = "Aapki jaankari mil gayi. PDF bheja jaa raha hai. Dhanyavaad."
            elif language == "mr": prompt = "Mahiti milali. PDF pathavat aahe. Dhanyavad."
            elif language == "ta": prompt = "Thagaval kidaithathu. PDF anuppapadugirathu. Nandri."
            else: prompt = "Information collected. Sending your PDF. Thank you."
            is_done = True
        else:
            new_state = "ACTIVE"
            is_done = False
            # Get prompt for the FIRST missing field
            from services.nlp_service import get_follow_up_question
            q_dict = get_follow_up_question([missing[0]], language)
            prompt = q_dict.get(language, q_dict.get("en", "Please provide more information."))

        # 6. Save back to Firebase
        context["collectedInfo"] = collected_info
        context["currentState"] = new_state
        update_session_context(session_id, context)

        # Log turn
        append_conversation_turn(session_id, {
            "transcript": transcript,
            "bot_prompt": prompt,
            "entities_found": new_entities,
            "missing_fields": missing
        })

        return {
            "prompt": prompt,
            "done": is_done,
            "new_state": new_state,
            "collected": collected_info,
            "missing": missing
        }

# Singleton
ivr_flow = DynamicIVRFlow()
