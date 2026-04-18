"""
routers/twilio_ivr.py — Twilio Voice Webhook Endpoint
Handles incoming phone calls from a Twilio Number.
Generates TwiML to speak prompts and gather speech input.
"""

import os
from fastapi import APIRouter, Request, BackgroundTasks
from fastapi.responses import HTMLResponse

router = APIRouter()

@router.post("/incoming")
async def twilio_incoming(request: Request):
    """
    Webhook triggered when someone calls the Twilio number.
    Returns TwiML to greet the caller and ask for language.
    """
    try:
        from twilio.twiml.voice_response import VoiceResponse, Gather
    except ImportError:
        return HTMLResponse(content="<Response><Say>Twilio package not installed.</Say></Response>", media_type="application/xml")

    form = await request.form()
    call_sid = form.get("CallSid", "unknown")
    caller = form.get("From", "unknown")

    response = VoiceResponse()

    # Create a <Gather> verb to collect speech
    gather = Gather(
        input="speech dtmf",
        action=f"/api/v1/ivr/process_speech?session={call_sid}&caller={caller}",
        method="POST",
        speechTimeout="auto",
        language="hi-IN" # Default to Hindi for the greeting
    )

    # Greeting in multiple languages
    gather.say("Swasthya Saathi mein aapka swagat hai. Hindi ke liye, kripya apna naam aur umar bataein.", language="hi-IN")
    gather.say("Welcome to Swasthya Saathi. Please speak your name and age.", language="en-IN")

    response.append(gather)
    
    # If no input, loop back
    response.redirect("/api/v1/ivr/incoming")

    return HTMLResponse(content=str(response), media_type="application/xml")


@router.post("/process_speech")
async def twilio_process_speech(request: Request, session: str, caller: str, background_tasks: BackgroundTasks):
    """
    Receives transcribed speech from Twilio, passes it to the IVR Flow,
    and returns TwiML for the next state.
    """
    try:
        from twilio.twiml.voice_response import VoiceResponse, Gather
    except ImportError:
        return HTMLResponse(content="<Response><Say>Error</Say></Response>", media_type="application/xml")

    form = await request.form()
    speech_result = form.get("SpeechResult", "")
    
    # Process speech through our centralized IVR flow state machine
    try:
        # Avoid importing at top level if it creates a circular dependency
        import sys
        sys.path.append(os.path.join(os.path.dirname(__file__), '../../ivr'))
        from ivr_flow import ivr_flow
        
        # Detect language (simplified here, uses Hindi as base)
        # Advance state based on spoken input
        turn_result = ivr_flow.process_turn(session_id=session, transcript=speech_result, mode="citizen")
        
        prompt = turn_result["prompt"]
        is_done = turn_result["done"]
        new_state = turn_result["new_state"]
        
    except Exception as e:
        prompt = f"Sorry, an error occurred: {str(e)[:50]}"
        is_done = True

    response = VoiceResponse()

    if is_done:
        response.say(prompt, language="hi-IN")
        
        # If successfully reached DONE, trigger Zero-Literacy WhatsApp Audio + ASHA Alert
        if new_state == "DONE":
            # Extract schemes in a real app, mock sending here for hackathon
            summary_text_hi = "Namaste. Swasthya Saathi anusar, aap Janani Suraksha Yojana ke patr hain. Nazdiki aspatal PHC Ambattur 3 km door hai. Wahan jate samay apna Aadhaar le jana na bhoolein."
            
            # Send WhatsApp with Audio Summary to Citizen
            from services.whatsapp_service import generate_audio_summary, send_whatsapp_alert
            audio_filename = generate_audio_summary(summary_text_hi, language="hi")
            background_tasks.add_task(
                send_whatsapp_alert,
                caller,
                "[Swasthya Saathi - Entitlement Audio]",
                audio_filename
            )

            # Send WhatsApp Alert to ASHA Worker
            asha_number = os.getenv("ASHA_PHONE_NUMBER", "+919999999999")
            asha_alert = f"🚨 *ASHA ALERT*\nNew citizen assessment completed.\nPhone: {caller}\nNeeds: ANC Checkup / PM-JAY Enquiry\nDistance: 3km from PHC."
            background_tasks.add_task(
                send_whatsapp_alert,
                asha_number,
                asha_alert
            )
            
    else:
        # Continue conversation
        gather = Gather(
            input="speech",
            action=f"/api/v1/ivr/process_speech?session={session}&caller={caller}",
            method="POST",
            speechTimeout="auto",
            language="hi-IN"
        )
        gather.say(prompt, language="hi-IN")
        response.append(gather)
        # Loop if no input
        response.redirect(f"/api/v1/ivr/process_speech?session={session}&caller={caller}")

    return HTMLResponse(content=str(response), media_type="application/xml")

