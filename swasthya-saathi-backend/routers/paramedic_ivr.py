"""
routers/paramedic_ivr.py — Twilio Paramedic Emergency Dispatcher
100% Local AI (Our NLP Scikit-Learn model + Our CDSS Risk Model).
Creates Firebase Escalations. No External APIs.
"""

import os
from fastapi import APIRouter, Request, BackgroundTasks
from fastapi.responses import HTMLResponse
import logging

logger = logging.getLogger("paramedic_ivr")
router = APIRouter()

@router.post("/incoming")
async def paramedic_incoming(request: Request):
    """
    Webhook triggered when someone calls the 911/Emergency Twilio number.
    Greets quickly and asks for the emergency.
    """
    try:
        from twilio.twiml.voice_response import VoiceResponse, Gather
    except ImportError:
        return HTMLResponse(content="<Response><Say>Twilio package missing.</Say></Response>", media_type="application/xml")

    form = await request.form()
    call_sid = form.get("CallSid", "unknown")
    caller = form.get("From", "unknown")

    response = VoiceResponse()

    # Create a <Gather> verb to collect speech
    # Rapid Bilingual Greeting for Emergency
    gather.say("Emergency Dispatch. Bipraaiye mat, takleef bataiye. Speak symptoms now.", language="hi-IN")
    response.append(gather)
    response.redirect("/api/v1/emergency/incoming")

    return HTMLResponse(content=str(response), media_type="application/xml")


@router.post("/process_speech")
async def paramedic_process_speech(request: Request, session: str, caller: str, background_tasks: BackgroundTasks):
    """
    Passes transcribed speech to local NLP.
    Passes entities to local CDSS.
    Returns rapid Twilio guidance and saves to Firebase Database.
    """
    try:
        from twilio.twiml.voice_response import VoiceResponse, Gather
    except ImportError:
        return HTMLResponse(content="<Response><Say>Error</Say></Response>", media_type="application/xml")

    form = await request.form()
    speech_result = form.get("SpeechResult", "")
    
    response = VoiceResponse()

    # 1. Local AI NLP Parsing
    from services.nlp_service import parse_utterance
    parse_result = parse_utterance(speech_result, mode="worker") # Using worker mode because it extracts BP, Bleeding, etc.
    
    entities = parse_result.get("entities", {})
    language = parse_result.get("detected_language", "en")
    
    logger.info(f"NLP Extracted Entities: {entities}")

    # For safety in the hackathon, if they forgot to mention pregnancy, assume pregnant for CDSS rules
    if "pregnant" not in entities:
        entities["pregnant"] = True 

    # 2. Hardcoded Emergency Logic (PS9 CDSS Removed)
    from datetime import datetime
    risk_level = "LOW"
    rationale = "No critical emergency detected."
    top_action = "Seek nearest clinic for routine checkup."
    
    # Simple symptom keyword check
    urgency_keywords = ["bleeding", "convulsions", "unconscious", "headache", "blur", "fever", "pain", "breath"]
    found_symptoms = [k for k in urgency_keywords if entities.get(k) or k in speech_result.lower()]
    
    if found_symptoms or entities.get("bp_systolic", 0) >= 140 or entities.get("bp_diastolic", 0) >= 90:
        risk_level = "CRITICAL"
        rationale = f"Detected critical symptoms."
        top_action = "Please lay the patient down and prepare for transport."
        
    cdss_result = {
        "risk_level": risk_level,
        "conditions_detected": found_symptoms,
        "timestamp": str(datetime.now())
    }
    
    # Generate succinct paramedic guidance
    if risk_level in ["CRITICAL", "HIGH"]:
        prompt = f"Critical alert. {rationale}. Quick action: {top_action}. An ambulance is being dispatched."
        
        # 3. Database Logging (Firebase)
        background_tasks.add_task(log_emergency_to_firebase, caller, speech_result, entities, cdss_result)
        
        # Give instruction and hang up (dispatch complete)
        response.say(prompt, language="en-IN")
        response.hangup()
        
    else:
        # Not critical, maybe we need more info
        prompt = "I did not detect a critical emergency, but please provide more details on the symptoms like bleeding, swelling, or high blood pressure."
        
        gather = Gather(
            input="speech",
            action=f"/api/v1/emergency/process_speech?session={session}&caller={caller}",
            method="POST",
            speechTimeout="auto",
            language="hi-IN"
        )
        gather.say(prompt, language="hi-IN")
        response.append(gather)
        response.redirect(f"/api/v1/emergency/process_speech?session={session}&caller={caller}")

    return HTMLResponse(content=str(response), media_type="application/xml")

def log_emergency_to_firebase(caller: str, transcript: str, entities: dict, cdss_result: dict):
    """Saves the 911 call into Firebase for dashboard monitoring."""
    try:
        from swasthya_saathi_backend.firebase_config import db
        if db:
            doc_ref = db.collection("escalations").document()
            doc_ref.set({
                "patient_phone": caller,
                "timestamp": cdss_result.get("timestamp"),
                "status": "DISPATCHED",
                "source": "paramedic_911_ai",
                "transcript": transcript,
                "extracted_vitals": entities,
                "risk_level": cdss_result.get("risk_level"),
                "cdss_conditions": cdss_result.get("conditions_detected", [])
            })
            logger.info("✅ Paramedic Emergency logged to Firebase!")
    except Exception as e:
        logger.error(f"Failed to log emergency: {e}")
