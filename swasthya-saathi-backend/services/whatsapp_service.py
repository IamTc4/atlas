"""
whatsapp_service.py — Zero-literacy WhatsApp notifications via Twilio
Generates an audio MP3 summary and sends via WhatsApp + visual text.
"""

import os
import uuid
import logging
from gtts import gTTS
from twilio.rest import Client

logger = logging.getLogger("whatsapp_service")

TWILIO_SID = os.getenv("TWILIO_ACCOUNT_SID", "")
TWILIO_TOKEN = os.getenv("TWILIO_AUTH_TOKEN", "")
# Twilio WhatsApp Sandbox number formatting
TWILIO_WA_FROM = f"whatsapp:{os.getenv('TWILIO_FROM_NUMBER', '+14155238886')}"

STATIC_DIR = os.path.join(os.path.dirname(__file__), "../static")
os.makedirs(STATIC_DIR, exist_ok=True)

def generate_audio_summary(text: str, language: str = "hi") -> str:
    """Generates an MP3 via gTTS and returns the filename."""
    filename = f"summary_{uuid.uuid4().hex[:8]}.mp3"
    filepath = os.path.join(STATIC_DIR, filename)
    
    try:
        # Map our internal lang codes to gTTS lang codes
        lang_map = {"hi": "hi", "mr": "mr", "ta": "ta", "en": "en"}
        tts = gTTS(text=text, lang=lang_map.get(language, "hi"))
        tts.save(filepath)
        return filename
    except Exception as e:
        logger.error(f"TTS generation failed: {e}")
        return ""


def send_whatsapp_alert(to_number: str, message: str, media_filename: str = None) -> bool:
    """Send WhatsApp message with optional audio attachment."""
    if not TWILIO_SID or not TWILIO_TOKEN:
        logger.warning("Twilio keys not set. Simulating WhatsApp send.")
        logger.info(f"[SIMULATED WHATSAPP to {to_number}]: {message}")
        if media_filename:
            logger.info(f"[SIMULATED WHATSAPP AUDIO]: {media_filename}")
        return True

    # Normalize phone
    phone = to_number
    if not phone.startswith("+"):
        phone = f"+91{phone[-10:]}"
    
    wa_to = f"whatsapp:{phone}"

    try:
        client = Client(TWILIO_SID, TWILIO_TOKEN)
        
        kwargs = {
            "body": message,
            "from_": TWILIO_WA_FROM,
            "to": wa_to
        }
        
        if media_filename:
            # We assume NGROK_URL is set globally
            base_url = os.getenv("NGROK_URL", "http://localhost:8000")
            # Convert http to https for Twilio if using ngrok
            if base_url.startswith("http://") and "ngrok" in base_url:
                base_url = base_url.replace("http://", "https://")
                
            media_url = f"{base_url}/static/{media_filename}"
            kwargs["media_url"] = [media_url]

        msg = client.messages.create(**kwargs)
        logger.info(f"✅ WhatsApp sent to {phone}. SID: {msg.sid}")
        return True
    except Exception as e:
        logger.error(f"WhatsApp send failed: {e}")
        return False
