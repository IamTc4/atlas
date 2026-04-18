"""
ivr/twilio_handler.py — Twilio IVR webhook handler (FastAPI router)
Handles incoming calls: language selection, voice conversation, emergency routing.
Set the Twilio webhook to: POST https://your-backend.com/ivr/voice
"""

from fastapi import APIRouter, Form, Request, Response, BackgroundTasks
from fastapi.responses import PlainTextResponse
import urllib.parse
import logging
from datetime import datetime, timezone
import uuid

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/ivr", tags=["IVR"])


# ── TwiML helpers ─────────────────────────────────────────────────────────────

def _twiml(body: str) -> Response:
    """Return a TwiML XML response."""
    xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<Response>
{body}
</Response>"""
    return Response(content=xml, media_type="application/xml")


def _say(text: str, language_code: str = "hi-IN", voice: str = "Polly.Aditi") -> str:
    """
    Twilio <Say> verb.
    Voices: Polly.Aditi (hi-IN), Polly.Raveena (en-IN), Polly.Mia (ta-IN partial)
    """
    return f'<Say voice="{voice}" language="{language_code}">{text}</Say>'


def _gather(action: str, inputs: str = "speech dtmf",
            speech_timeout: str = "auto", language: str = "hi-IN",
            num_digits: int = 1) -> str:
    return (f'<Gather input="{inputs}" action="{action}" '
            f'speechTimeout="{speech_timeout}" '
            f'language="{language}" numDigits="{num_digits}">')


def _redirect(url: str) -> str:
    return f'<Redirect method="POST">{url}</Redirect>'


# ── Language config ───────────────────────────────────────────────────────────

LANGUAGES = {
    "1": {"code": "hi", "twilio_lang": "hi-IN", "voice": "Polly.Aditi",
          "name": "Hindi", "greeting": "Namaste! Main Swasthya Saathi hoon."},
    "2": {"code": "mr", "twilio_lang": "hi-IN", "voice": "Polly.Aditi",
          "name": "Marathi", "greeting": "Namaskar! Mi Swasthya Saathi aahey."},
    "3": {"code": "ta", "twilio_lang": "ta-IN", "voice": "Polly.Raveena",
          "name": "Tamil", "greeting": "Vanakkam! Naan Swasthya Saathi."},
    "4": {"code": "en", "twilio_lang": "en-IN", "voice": "Polly.Raveena",
          "name": "English", "greeting": "Hello! I am Swasthya Saathi."},
}


# ── In-memory session state for IVR (demo; use Redis/Firestore in prod) ────────
_ivr_sessions: dict = {}


def _get_session(session_id: str) -> dict:
    if session_id not in _ivr_sessions:
        _ivr_sessions[session_id] = {
            "state": "LANGUAGE_SELECT",
            "lang": "1",
            "collected": {},
            "callSid": session_id,
            "startTime": datetime.now(timezone.utc).isoformat(),
        }
    return _ivr_sessions[session_id]


# ── IVR call entry point ──────────────────────────────────────────────────────

@router.post("/voice")
async def incoming_call(
    request: Request,
    CallSid: str = Form(...),
    From: str = Form(""),
    To: str = Form(""),
):
    """Twilio webhook — called when someone dials the IVR number."""
    session = _get_session(CallSid)
    session["from"] = From

    # Log to Firestore (wrapped in try-except to prevent hangs)
    try:
        from firebase_config import fs_add
        fs_add("ivr_calls", {
            "callSid": CallSid,
            "from": From,
            "to": To,
            "startTime": session["startTime"],
        })
    except Exception as e:
        logger.warning(f"Firebase logging skipped: {e}")

    # 🚨 [BROWSER FEATURE] Direct AI Routing
    # If the call is from our web dialer (using To="ai_agent"), skip the menu
    if To == "ai_agent" or "Client" in From:
        logger.info("🌐 Browser call detected. Routing directly to English AI Agent.")
        session["lang"] = "en" # Default to English for web demo
        return await select_language(CallSid=CallSid, Digits="4") # 4 is English in the menu

    body = (
        '<Pause length="1"/>'
        + _say(
            "Swasthya Saathi mein aapka swagat hai. "
            "Apni bhasha chunne ke liye ek dabayein Hindi ke liye, "
            "do dabayein Marathi ke liye, teen dabayein Tamil ke liye, "
            "chaar dabayein English ke liye.",
            language_code="hi-IN",
            voice="Polly.Aditi",
        )
        + _gather(action="/api/v1/ivr/language", inputs="dtmf", language="hi-IN")
        + "   " + _say("Kripya ek, do, teen, ya chaar dabayein.", language_code="hi-IN")
        + "</Gather>"
        + _say("Hum aapko vapis call karenge. Dhanyavaad.", language_code="hi-IN")
    )
    return _twiml(body)


@router.post("/language")
async def select_language(
    CallSid: str = Form(...),
    Digits: str = Form(""),
    SpeechResult: str = Form(""),
):
    """User selects language via DTMF or speech."""
    session = _get_session(CallSid)
    # ... existing selects_language code follows ...

@router.post("/proactive_init")
async def proactive_init(
    CallSid: str = Form(...),
    From: str = Form(""),
    To: str = Form(""),
    reason: str = "follow-up",
    name: str = "Citizen"
):
    """Twilio voice webhook — landing for OUTBOUND Agent calls."""
    session = _get_session(CallSid)
    session["from"] = To # In outbound, the user is the 'To'
    
    # Log to Firestore
    try:
        from firebase_config import fs_add
        fs_add("ivr_calls", {
            "callSid": CallSid,
            "from": From,
            "to": To,
            "startTime": session["startTime"],
            "type": "outbound",
            "reason": reason
        })
    except Exception:
        pass

    # Use the Agent to generate a PROACTIVE greeting
    from services.agent_service import agent_service
    intro_prompt = f"System: Call the user {name} proactively for this reason: {reason}. Start the conversation in Hinglish briefly."
    # If agent is disabled, use fallback
    greeting = agent_service.process_utterance(intro_prompt, []) if agent_service.agent_executor else f"Namaste {name}, main Swasthya Saathi bol raha hoon health follow-up ke liye."

    body = (
        '<Pause length="2"/>'
        + _say(greeting, language_code="hi-IN")
        + _gather(action="/api/v1/ivr/query", inputs="speech", language="hi-IN")
    )
    return _twiml(body)

    # Map speech to digit
    speech = SpeechResult.lower().strip()
    digit = Digits.strip() or (
        "1" if "hindi" in speech
        else "2" if "marathi" in speech
        else "3" if "tamil" in speech or "tamizh" in speech
        else "4" if "english" in speech
        else "1"  # default Hindi
    )

    lang_conf = LANGUAGES.get(digit, LANGUAGES["1"])
    session["lang"] = digit
    session["lang_conf"] = lang_conf
    session["state"] = "GREETING"

    body = (
        _say(lang_conf["greeting"], language_code=lang_conf["twilio_lang"], voice=lang_conf["voice"])
        + '<Pause length="0.5"/>'
        + _say(
            _greeting_prompt(lang_conf["code"]),
            language_code=lang_conf["twilio_lang"],
            voice=lang_conf["voice"],
        )
        + _gather(
            action="/api/v1/ivr/query",
            inputs="speech",
            language=lang_conf["twilio_lang"],
        )
        + "</Gather>"
    )
    return _twiml(body)


@router.post("/query")
async def process_query(
    CallSid: str = Form(...),
    SpeechResult: str = Form(""),
    Confidence: str = Form("0"),
):
    """Process user's spoken query → call NLP → return response."""
    session = _get_session(CallSid)
    lang_conf = session.get("lang_conf", LANGUAGES["1"])
    transcript = SpeechResult.strip()

    if not transcript:
        # No speech detected
        body = (
            _say(_no_speech_prompt(lang_conf["code"]),
                 language_code=lang_conf["twilio_lang"],
                 voice=lang_conf["voice"])
            + _gather(action="/api/v1/ivr/query", inputs="speech",
                      language=lang_conf["twilio_lang"])
            + "</Gather>"
        )
        return _twiml(body)

    # ── Emotion check ──────────────────────────────────────────────────
    try:
        from services.emotion_detector import emotion_detector
        emotion = emotion_detector.analyse(transcript)
        if emotion["triggeredEmergency"]:
            return _twiml(
                _say(_emergency_msg(lang_conf["code"]),
                     language_code=lang_conf["twilio_lang"],
                     voice=lang_conf["voice"])
                + '<Pause length="1"/>'
                + _say("108 par call karein. Hum aapke liye ambulance bhejte hain.",
                       language_code="hi-IN", voice="Polly.Aditi")
                + '<Hangup/>'
            )
    except Exception:
        pass

    # ── NLP parse ─────────────────────────────────────────────────────
    reply_text = await _nlp_reply(transcript, lang_conf["code"], CallSid, session)

    body = (
        _say(reply_text, language_code=lang_conf["twilio_lang"], voice=lang_conf["voice"])
        + '<Pause length="0.8"/>'
        + _say(_anything_else(lang_conf["code"]),
               language_code=lang_conf["twilio_lang"], voice=lang_conf["voice"])
        + _gather(action="/api/v1/ivr/query", inputs="speech",
                  language=lang_conf["twilio_lang"], speech_timeout="4")
        + "</Gather>"
        + _say(_goodbye(lang_conf["code"]), language_code=lang_conf["twilio_lang"],
               voice=lang_conf["voice"])
        + '<Hangup/>'
    )

    # Log conversation
    try:
        from firebase_config import append_conversation_turn
        append_conversation_turn(CallSid, {
            "type": "ivr_turn",
            "transcript": transcript,
            "reply": reply_text,
            "confidence": Confidence,
        })
    except Exception:
        pass

    return _twiml(body)


@router.post("/simulate")
async def simulate_voice_query(data: dict):
    """
    JSON simulation endpoint for browser voice assistant.
    Bypasses TwiML/XML and returns direct JSON.
    """
    transcript = data.get("text", "").strip()
    session_id = data.get("session_id", "demo_browser")
    lang_code = data.get("lang", "en") # Default to english for browser demo
    
    session = _get_session(session_id)
    # Mock lang_conf for English simulator
    if "lang_conf" not in session:
        session["lang_conf"] = LANGUAGES["4"] # English
        
    reply_text = await _nlp_reply(transcript, lang_code, session_id, session)
    
    return {
        "reply": reply_text,
        "session_id": session_id,
        "status": "ok"
    }


@router.post("/status")
async def call_status(
    background_tasks: BackgroundTasks,
    CallSid: str = Form(...),
    From: str = Form(""),
    CallStatus: str = Form(""),
    CallDuration: str = Form("0"),
):
    """Twilio status callback — called when call ends."""
    try:
        from firebase_config import fs_update
        fs_update("ivr_calls", CallSid, {
            "status": CallStatus,
            "durationSeconds": int(CallDuration),
        })
        
        # 🚨 [2G FEATURE] Missed Call Detection
        # If call was missed or very short (< 3s), trigger proactive callback
        if int(CallDuration) <= 3 and CallStatus in ["completed", "no-answer", "busy"]:
            logger.info(f"🚩 Missed call detected from {From}. Triggering Agentic Call-back...")
            background_tasks.add_task(_trigger_proactive_callback, From)
            
    except Exception as e:
        logger.warning(f"Status update error: {e}")
    return PlainTextResponse("ok")

async def _trigger_proactive_callback(to_phone: str):
    """Helper to wait and trigger the proactive agent call."""
    import asyncio
    await asyncio.sleep(10) # Wait for their line to be free
    try:
        from scripts.trigger_outbound_call import trigger_call
        trigger_call(to_phone, reason="follow-up", name="Citizen")
    except Exception as e:
        logger.error(f"Callback failed: {e}")


# ── NLP integration ───────────────────────────────────────────────────────────

async def _nlp_reply(transcript: str, lang: str, session_id: str, session: dict) -> str:
    """Call backend NLP (Agentic if possible) → return reply."""
    try:
        from services.nlp_service import parse_utterance
        
        # Get chat history from session (or fetch from DB/Firestore)
        chat_history = session.get("chat_history", [])
        
        # Use the upgraded parse_utterance
        result = parse_utterance(transcript, mode="citizen", chat_history=chat_history)
        
        if result.get("is_agentic"):
            reply_text = result["agent_response"]
            # Save turn to history
            chat_history.append({"role": "human", "content": transcript})
            chat_history.append({"role": "ai", "content": reply_text})
            session["chat_history"] = chat_history[-6:]  # Keep last 3 turns
            return reply_text
        
        # Legacy Fallback Logic (simplified for brevity)
        intent = result.get("intent")
        if intent == "scheme_inquiry":
            return "Aap yojanaon ke bare mein pucha rahe hain. Jald hi aapko jankari milegi."
        
        return _fallback_reply(lang)
    except Exception as e:
        logger.warning(f"NLP reply error: {e}")
        return _fallback_reply(lang)


# ── Static prompt strings ─────────────────────────────────────────────────────

def _greeting_prompt(lang: str) -> str:
    return {
        "hi": "Kripya apna sawal bolein. Main aapki madad karunga.",
        "mr": "Kripaya tumcha prashna sanga. Mi tumchi madad karein.",
        "ta": "Ungal kelvi sollunga. Naan urai seiven.",
        "en": "Please ask your question. I will help you.",
    }.get(lang, "Kripya apna sawal bolein.")


def _no_speech_prompt(lang: str) -> str:
    return {
        "hi": "Maafi kijiye, main aapki awaaz nahi sun saka. Dobara bolein.",
        "mr": "Maafi kara, mi tumchi awaaz aiku shaklo nahi. Parun sanga.",
        "ta": "Maaf, enakku unkal kuralai kelkkavillai. Meedum sollunga.",
        "en": "Sorry, I could not hear you. Please say again.",
    }.get(lang, "Dobara bolein.")


def _emergency_msg(lang: str) -> str:
    return {
        "hi": "Aapko turant madad chahiye. Kripya 108 par call karein.",
        "mr": "Tumhala tatkalik madad aahe. 108 var call kara.",
        "ta": "Ungalukku udhavi thevai. 108 ir dial sollunga.",
        "en": "You need immediate help. Please call 108.",
    }.get(lang, "Kripya 108 par call karein.")


def _anything_else(lang: str) -> str:
    return {
        "hi": "Kya aur kuch poochhna chahenge?",
        "mr": "Aar kahi vicharayche aahe ka?",
        "ta": "Vera yedhavadhu ketka venduma?",
        "en": "Is there anything else you would like to ask?",
    }.get(lang, "Kya aur poochhna chahenge?")


def _goodbye(lang: str) -> str:
    return {
        "hi": "Dhanyavaad. Swasthya Saathi mein aapka swagat hai. Namaste.",
        "mr": "Dhanyavad. Swasthya Saathit aapala swagat. Namaskar.",
        "ta": "Nandri. Swasthya Saathi il ungalai varaverkinom. Vanakkam.",
        "en": "Thank you. Goodbye from Swasthya Saathi.",
    }.get(lang, "Dhanyavaad. Namaste.")


def _fallback_reply(lang: str) -> str:
    return {
        "hi": "Mujhe khed hai, main iska jawab nahi dey sakta. Kripya nazdiki ASHA worker se milein.",
        "mr": "Mala maafi asave, ya prashnala uttar deu shakat nahi. ASHA karyakartyala bheta.",
        "ta": "Mannikavum, idharku padhil sollavil. ASHA worker il paarkavum.",
        "en": "I am sorry, I cannot answer this. Please visit your local ASHA worker.",
    }.get(lang, "Main jawab nahi dey sakta.")
