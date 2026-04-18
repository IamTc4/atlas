"""
services/nlp_service.py — Intent Classification & Entity Extraction
Rule-based first (guaranteed explainability), embedding-enhanced optional.
Supports Hindi, Marathi, English, Tamil.
"""

import re
import os
import pickle
import logging
from typing import Dict, List, Optional, Tuple

logger = logging.getLogger("nlp_service")

# Try loading the AI Intent Classifier
AI_INTENT_MODEL = None
try:
    model_path = os.path.join(os.path.dirname(__file__), "..", "ml_models", "intent_model.pkl")
    if os.path.exists(model_path):
        with open(model_path, "rb") as f:
            AI_INTENT_MODEL = pickle.load(f)
            logger.info("✅ ML Intent Classifier Pipeline loaded successfully.")
except Exception as e:
    logger.warning(f"Could not load custom AI Intent Model: {e}")

# ─── Citizen Mode Intents ─────────────────────────────────────────────────────
CITIZEN_INTENT_KEYWORDS = {
    "scheme_inquiry": {
        "en": ["scheme", "yojana", "benefit", "help", "government", "program", "card"],
        "hi": ["योजना", "मदद", "सहायता", "लाभ", "कार्ड", "सरकार"],
        "mr": ["योजना", "मदत", "सहाय्य", "लाभ", "कार्ड", "सरकार"],
        "ta": ["திட்டம்", "உதவி", "அரசு", "பயன்"],
    },
    "pregnancy_support": {
        "en": ["pregnant", "pregnancy", "baby", "delivery", "antenatal", "maternity"],
        "hi": ["गर्भवती", "गर्भावस्था", "प्रसव", "बच्चा", "शिशु", "माँ"],
        "mr": ["गर्भवती", "गर्भावस्था", "प्रसव", "बाळ", "आई"],
        "ta": ["கர்ப்பம்", "குழந்தை", "பிரசவம்"],
    },
    "symptom_report": {
        "en": ["pain", "bleeding", "fever", "problem", "sick", "unwell", "vomit"],
        "hi": ["दर्द", "खून", "बुखार", "समस्या", "बीमार", "उल्टी", "कमजोरी"],
        "mr": ["दुखणे", "रक्त", "ताप", "समस्या", "आजारी", "उलटी"],
        "ta": ["வலி", "இரத்தம்", "காய்ச்சல்", "பிரச்சனை"],
    },
    "facility_finder": {
        "en": ["hospital", "clinic", "doctor", "PHC", "health centre", "nearest"],
        "hi": ["अस्पताल", "डॉक्टर", "क्लिनिक", "स्वास्थ्य", "नजदीक", "दवाखाना"],
        "mr": ["रुग्णालय", "डॉक्टर", "क्लिनिक", "आरोग्य", "जवळ", "दवाखाना"],
        "ta": ["மருத்துவமனை", "மருத்துவர்", "கிளினிக்"],
    },
    "entitlement_check": {
        "en": ["ration", "BPL", "card", "entitled", "eligible", "document"],
        "hi": ["राशन", "बीपीएल", "कार्ड", "पात्र", "दस्तावेज"],
        "mr": ["रेशन", "बीपीएल", "कार्ड", "पात्र", "कागद"],
        "ta": ["ரேஷன்", "கார்டு", "தகுதி"],
    },
}

# ─── Worker Mode Intents ──────────────────────────────────────────────────────
WORKER_INTENT_KEYWORDS = {
    "vitals_entry": {
        "en": ["BP", "blood pressure", "MUAC", "haemoglobin", "temperature", "pulse", "oxygen"],
        "hi": ["बीपी", "रक्तचाप", "एमयूएसी", "हीमोग्लोबिन", "तापमान"],
    },
    "fetal_assessment": {
        "en": ["FHR", "fetal", "foetal", "heartbeat", "movement", "lie", "presentation"],
        "hi": ["शिशु", "दिल", "हलचल", "पेश", "गर्भस्थ"],
        "mr": ["गर्भ", "हृदय", "हालचाल"],
    },
    "risk_assess": {
        "en": ["risk", "assess", "danger", "emergency", "serious", "concern"],
        "hi": ["जोखिम", "आकलन", "खतरा", "आपातकाल"],
    },
    "referral_needed": {
        "en": ["refer", "transfer", "send", "higher facility", "CHC", "district"],
        "hi": ["रेफर", "भेजना", "उच्च", "डीएच"],
    },
}

# ─── Entity Extraction Patterns ───────────────────────────────────────────────
BP_PATTERN = re.compile(
    r'(?:bp|blood\s*pressure|रक्तचाप|बीपी)?\s*(\d{2,3})\s*(?:over|/|per)\s*(\d{2,3})',
    re.IGNORECASE
)
MUAC_PATTERN = re.compile(r'(\d{1,2}(?:\.\d)?)\s*cm\s*(?:muac|arm)?', re.IGNORECASE)
WEEKS_PATTERN = re.compile(r'(\d{1,2})\s*(?:weeks?|hafte|सप्ताह|आठवडे)', re.IGNORECASE)
HB_PATTERN = re.compile(r'(?:hb|haemoglobin|hemoglobin|हीमोग्लोबिन)\s*[=:]\s*(\d+(?:\.\d)?)', re.IGNORECASE)
FHR_PATTERN = re.compile(r'(?:fhr|fetal\s*heart)\s*[=:]?\s*(\d{2,3})', re.IGNORECASE)
AGE_PATTERN = re.compile(r'(\d{1,3})\s*(?:years?\s*old|year|साल|वर्ष|वय)', re.IGNORECASE)
GLUCOSE_PATTERN = re.compile(r'(?:glucose|sugar|ग्लूकोज)\s*[=:]?\s*(\d{2,3})', re.IGNORECASE)

SYMPTOM_KEYWORDS = {
    "oedema": ["oedema", "edema", "swelling", "swollen", "सूजन", "सुजन", "sujan"],
    "headache": ["headache", "head ache", "सिर दर्द", "डोकेदुखी", "sir dard"],
    "visual_disturbance": ["vision", "blur", "visual", "आँखें", "दृष्टि"],
    "convulsions": ["convulsion", "fit", "seizure", "झटका", "दौरा"],
    "bleeding": ["bleeding", "blood", "खून", "रक्त", "raktasrav", "रक्तस्राव"],
    "leaking_liquor": ["leaking", "liquor", "amniotic", "water", "पानी"],
    "malpresentation": ["breech", "transverse", "malpresentation", "उल्टा"],
    "pallor": ["pale", "pallor", "anaemia", "anemia", "पीला", "पांडु"],
    "jaundice": ["jaundice", "yellow", "पीलिया"],
}

AGE_KEYWORDS_EN = ["pregnant", "years old"]
BPL_KEYWORDS = ["bpl", "below poverty", "ration card", "गरीब", "गरिबी", "दारिद्र्य"]


def classify_intent(text: str, mode: str = "citizen") -> Tuple[str, float]:
    """Classify intent from text using true ML, fallback to rules. mode: 'citizen' or 'worker'."""
    text_lower = text.lower()
    
    # 1. True AI / Machine Learning Classification for Citizen
    if mode == "citizen" and AI_INTENT_MODEL:
        try:
            probs = AI_INTENT_MODEL.predict_proba([text_lower])[0]
            best_idx = probs.argmax()
            confidence = float(probs[best_idx])
            best_intent = AI_INTENT_MODEL.classes_[best_idx]
            
            # If the model is reasonably confident, use its AI prediction!
            if confidence > 0.28:
                return best_intent, confidence
        except Exception as e:
            logger.error(f"AI Intent classification error: {e}")

    # 2. Rule-based Fallback (for Worker mode, or if AI model missing/uncertain)
    intent_dict = CITIZEN_INTENT_KEYWORDS if mode == "citizen" else WORKER_INTENT_KEYWORDS
    best_intent = "general_inquiry"
    best_score = 0

    for intent, lang_dict in intent_dict.items():
        score = 0
        for lang, keywords in lang_dict.items():
            for kw in keywords:
                if kw.lower() in text_lower or kw in text:
                    score += 1
        if score > best_score:
            best_score = score
            best_intent = intent

    confidence = min(1.0, best_score * 0.3)
    return best_intent, confidence


def extract_entities(text: str, mode: str = "citizen") -> dict:
    """Extract clinical/demographic entities from text."""
    entities = {}

    # BP
    bp_match = BP_PATTERN.search(text)
    if bp_match:
        entities["bp_systolic"] = int(bp_match.group(1))
        entities["bp_diastolic"] = int(bp_match.group(2))

    # MUAC
    muac_match = MUAC_PATTERN.search(text)
    if muac_match:
        entities["muac_cm"] = float(muac_match.group(1))

    # Weeks gestation
    weeks_match = WEEKS_PATTERN.search(text)
    if weeks_match:
        entities["weeks_gestation"] = int(weeks_match.group(1))

    # Haemoglobin
    hb_match = HB_PATTERN.search(text)
    if hb_match:
        entities["hb_gdl"] = float(hb_match.group(1))

    # FHR
    fhr_match = FHR_PATTERN.search(text)
    if fhr_match:
        entities["fhr_bpm"] = int(fhr_match.group(1))

    # Age
    age_match = AGE_PATTERN.search(text)
    if age_match:
        entities["age"] = int(age_match.group(1))

    # Blood glucose
    gluc_match = GLUCOSE_PATTERN.search(text)
    if gluc_match:
        entities["blood_glucose_mgdl"] = float(gluc_match.group(1))

    # Boolean symptoms
    text_lower = text.lower()
    for symptom, keywords in SYMPTOM_KEYWORDS.items():
        if any(kw.lower() in text_lower or kw in text for kw in keywords):
            entities[symptom] = True

    # Pregnancy
    pregnancy_words = ["pregnant", "pregnancy", "गर्भवती", "गर्भ", "गर्भावस्था"]
    if any(w.lower() in text_lower or w in text for w in pregnancy_words):
        entities["pregnant"] = True

    # BPL
    if any(kw.lower() in text_lower for kw in BPL_KEYWORDS):
        entities["income_bpl"] = True

    # States (basic)
    state_map = {
        "maharashtra": "MH", "mh": "MH", "महाराष्ट्र": "MH",
        "tamil": "TN", "tn": "TN", "tamilnadu": "TN",
        "up": "UP", "uttar pradesh": "UP",
    }
    for keyword, code in state_map.items():
        if keyword.lower() in text_lower:
            entities["state"] = code
            break

    # Name extraction (Heuristics for standalone or "mera naam X hai")
    name_match = re.search(r'(?:naam\s+|name\s+(?:is\s+)?|i\s+am\s+|mera\s+naam\s+)(\w+)', text_lower)
    if name_match:
        entities["name"] = name_match.group(1).title()
    elif len(text.split()) == 1 and not any(kw in text_lower for kw in BPL_KEYWORDS + ["haan", "nahi", "yes", "no"]):
        # Single word responses that aren't yes/no might be names or districts
        entities["name"] = text.strip().title()

    # District extraction (basic map)
    district_keywords = ["pune", "mumbai", "nagpur", "chennai", "madurai", "lucknow", "delhi", "bangalore"]
    for d in district_keywords:
        if d in text_lower:
            entities["district"] = d.title()

    return entities


def get_follow_up_question(missing_fields: List[str], language: str = "hi") -> Optional[dict]:
    """Return bilingual follow-up question for next missing field."""
    questions = {
        "name": {
            "en": "What is your name?",
            "hi": "Aapka naam kya hai?",
            "mr": "Tumcha nav kaahe?",
            "ta": "Ungal peyar enna?",
        },
        "district": {
            "en": "Which district do you live in?",
            "hi": "Aap kaun se jile mein rehte hain?",
            "mr": "Tumhi konate jilhe rahata?",
            "ta": "Neenga ethu maavattathil irukkireenga?",
        },
        "state": {
            "en": "Which state are you from?",
            "hi": "Aap kaunse state se hain?",
            "mr": "Tumcha state kaay aahe?",
            "ta": "நீங்கள் எந்த மாநிலத்தைச் சேர்ந்தவர்?",
        },
        "income_bpl": {
            "en": "Do you have a BPL ration card?",
            "hi": "Kya aapke paas BPL raashan card hai?",
            "mr": "Tumhyakade BPL raashan card aahe ka?",
            "ta": "Ungalukku BPL card irukkira?",
        },
        "pregnant": {
            "en": "Are you currently pregnant?",
            "hi": "Kya aap abhi garbhvati hain?",
            "mr": "Tumhi garbhvati aahat ka?",
            "ta": "நீங்கள் இப்போது கர்ப்பமாக இருக்கிறீர்களா?",
        },
        "weeks_gestation": {
            "en": "How many weeks pregnant are you?",
            "hi": "Aap kitne hafte se garbhvati hain?",
            "mr": "Tumhi kiti aathavde garbhvati aahat?",
        },
        "fhr": {
            "en": "What is the foetal heart rate (FHR)?",
            "hi": "Bhrun ka dil kitni baar dhadak raha hai (FHR)?",
        },
        "oedema": {
            "en": "Is there oedema (swelling) in the feet?",
            "hi": "Paon mein sujan hai kya?",
            "mr": "Paayaat sujan aahe ka?",
        },
        "age": {
            "en": "How old are you?",
            "hi": "Aapki umar kitni hai?",
            "mr": "Tumcha vay kiti aahe?",
            "ta": "உங்கள் வயது என்ன?",
        },
    }
    for field in missing_fields:
        if field in questions:
            q = questions[field]
            return {language: q.get(language, q.get("en", ""))}
    return None


def parse_utterance(text: str, mode: str = "citizen", chat_history: list = None) -> dict:
    """
    Full parse: Try Agentic reasoning first, then fallback to keywords.
    """
    from services.agent_service import agent_service
    from services.whisper_service import detect_language_from_text
    
    detected_lang = detect_language_from_text(text)
    
    # --- Agentic AI Path ---
    if agent_service.agent_executor:
        try:
            agent_response = agent_service.process_utterance(text, chat_history)
            # The agent handles both intent and follow-up
            return {
                "intent": "agent_handled",
                "confidence": 1.0,
                "entities": {},
                "missing_fields": [],
                "follow_up_question": None,
                "agent_response": agent_response,
                "detected_language": detected_lang,
                "is_agentic": True
            }
        except Exception as e:
            logger.warning(f"Agent reasoning failed: {e}. Falling back to keywords.")

    # --- Legacy Keyword/ML Fallback Path ---
    intent, confidence = classify_intent(text, mode)
    entities = extract_entities(text, mode)

    # Determine missing fields
    required_for_citizen = ["pregnant", "income_category", "state"]
    required_for_worker = ["bp_systolic", "weeks_gestation"]
    required = required_for_citizen if mode == "citizen" else required_for_worker
    missing_fields = [f for f in required if f not in entities]

    follow_up = get_follow_up_question(missing_fields, detected_lang)

    return {
        "intent": intent,
        "confidence": confidence,
        "entities": entities,
        "detected_language": detected_lang,
        "missing_fields": missing_fields,
        "follow_up_question": follow_up,
    }
