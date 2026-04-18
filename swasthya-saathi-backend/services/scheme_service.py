"""
services/scheme_service.py — Government Health Scheme Matching
Matches citizen profile to eligible schemes with bilingual explanations.
"""

import logging
from typing import List
from sqlalchemy.orm import Session
from database import Scheme

logger = logging.getLogger("scheme_service")

PRIORITY_RULES = {
    "PMJAY": "HIGH", "POSHAN": "HIGH", "RAN": "HIGH",
    "NIKSHAY": "HIGH", "UMMID": "HIGH", "ADIP": "HIGH"
}

def match_schemes(citizen_profile: dict, language: str, db: Session) -> List[dict]:
    """Match citizen to eligible schemes dynamically based on DB rules.
    Returns dicts with language-keyed fields that Flutter's _schemeCard() reads:
      name_en/name_hi/name_mr/name_ta, benefit_en/benefit_hi/benefit_mr/benefit_ta,
      enrollment_steps_en/enrollment_steps_hi/enrollment_steps_mr, scheme_type,
      documents_required, priority, website.
    """
    matched = []
    schemes_db = db.query(Scheme).all()

    for db_scheme in schemes_db:
        rules = db_scheme.eligibility_rules or {}
        is_eligible = True

        # Rule evaluation
        if "income_category" in rules:
            if citizen_profile.get("income_category") != rules["income_category"]:
                is_eligible = False

        # health_concern: only filter if citizen explicitly mentions a different concern
        if "health_concern" in rules:
            concern = citizen_profile.get("health_concern")
            if concern and concern != rules["health_concern"]:
                is_eligible = False
            # If no health_concern set by citizen, show scheme anyway (inclusive PS11 design)

        if "age_min" in rules:
            if (citizen_profile.get("age") or 0) < rules["age_min"]:
                is_eligible = False

        if "age_max" in rules:
            if (citizen_profile.get("age") or 999) > rules["age_max"]:
                is_eligible = False

        if "occupation" in rules:
            if citizen_profile.get("occupation") != rules["occupation"]:
                is_eligible = False

        if is_eligible:
            reason = {
                "en": "You are eligible for this scheme based on your profile.",
                "hi": "आप अपनी प्रोफ़ाइल के आधार पर इस योजना के लिए पात्र हैं।",
                "mr": "तुम्ही तुमच्या प्रोफाइलनुसार या योजनेसाठी पात्र आहात.",
                "ta": "உங்கள் சுயவிவரத்தின் அடிப்படையில் இந்த திட்டத்திற்கு நீங்கள் தகுதியானவர்."
            }.get(language, "Eligible")

            matched.append({
                # ── Pydantic model fields (for SchemeMatchResponse validation) ──
                "scheme_id":          db_scheme.id,
                "name":               db_scheme.name_en or db_scheme.id,
                "name_local":         getattr(db_scheme, f"name_{language}", db_scheme.name_en) or db_scheme.name_en,
                "eligibility_reason": reason,
                "benefit_summary":    getattr(db_scheme, f"benefit_{language}", db_scheme.benefit_en) or db_scheme.benefit_en or "",
                "documents_required": db_scheme.documents_required or [],
                "enrollment_steps":   getattr(db_scheme, f"enrollment_steps_{language}", None) or db_scheme.enrollment_steps_en or [],
                "priority":           PRIORITY_RULES.get(db_scheme.id, "MEDIUM"),
                "website":            db_scheme.website,
                # ── Flutter _schemeCard() reads these language-keyed fields ──
                "name_en":            db_scheme.name_en or db_scheme.id,
                "name_hi":            db_scheme.name_hi or db_scheme.name_en or db_scheme.id,
                "name_mr":            db_scheme.name_mr or db_scheme.name_en or db_scheme.id,
                "name_ta":            getattr(db_scheme, "name_ta", None) or db_scheme.name_en or db_scheme.id,
                "benefit_en":         db_scheme.benefit_en or "",
                "benefit_hi":         db_scheme.benefit_hi or db_scheme.benefit_en or "",
                "benefit_mr":         db_scheme.benefit_mr or db_scheme.benefit_en or "",
                "benefit_ta":         getattr(db_scheme, "benefit_ta", None) or db_scheme.benefit_en or "",
                "enrollment_steps_en": db_scheme.enrollment_steps_en or [],
                "enrollment_steps_hi": db_scheme.enrollment_steps_hi or db_scheme.enrollment_steps_en or [],
                "enrollment_steps_mr": db_scheme.enrollment_steps_mr or db_scheme.enrollment_steps_en or [],
                "scheme_type":        db_scheme.scheme_type or "general",
            })

    # Sort by priority
    order = {"HIGH": 0, "MEDIUM": 1, "LOW": 2}
    matched.sort(key=lambda s: order.get(s["priority"], 2))
    return matched



def get_summary_text(schemes: List[dict], language: str) -> str:
    """Generate voice-readable summary of matched schemes."""
    if not schemes:
        texts = {
            "en": "No matching schemes found based on your profile.",
            "hi": "Aapki profile ke anusar koi yojana nahi mili.",
            "mr": "Tumchya profile nusar koni yojana milali nahi.",
            "ta": "உங்கள் சுயவிவரத்தின்படி எந்த திட்டமும் கிடைக்கவில்லை.",
        }
        return texts.get(language, texts["en"])

    count = len(schemes)
    intro = {
        "en": f"Great news! You are eligible for {count} government health schemes.",
        "hi": f"Achchi khabar! Aap {count} sarkari swasthya yojanaon ke liye patr hain.",
        "mr": f"Changali baatmi! Tumhi {count} sarkari arogya yojanancha labh gheu shakta.",
        "ta": f"நல்ல செய்தி! நீங்கள் {count} அரசு சுகாதார திட்டங்களுக்கு தகுதியானவர்.",
    }.get(language, f"You are eligible for {count} schemes.")

    high = [s for s in schemes if s["priority"] == "HIGH"]
    if high:
        top = high[0]
        name = top.get("name_local") or top.get("name", "")
        detail = {
            "en": f"Most important: {name}",
            "hi": f"Sabse zaroori: {name}",
            "mr": f"Sabat mahatvachi: {name}",
            "ta": f"மிக முக்கியம்: {name}",
        }.get(language, f"Top scheme: {name}")
        return f"{intro} {detail}"

    return intro
