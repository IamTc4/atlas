"""
services/sms_agent_handler.py — Agentic SMS Triage for 2G Users
Provides a low-bandwidth text interface to the Health Navigator.
"""

import logging
from services.agent_service import agent_service
from services.sms_service import send_sms
from services.whisper_service import detect_language_from_text

logger = logging.getLogger("sms_agent")

def handle_incoming_sms(from_phone: str, body: str):
    """
    Main entry for SMS-based AI assistance.
    Processes text via Gemini and replies with clinical/scheme info.
    """
    logger.info(f"📩 Incoming SMS from {from_phone}: {body}")

    try:
        # 1. Detect Intent/Language
        lang = detect_language_from_text(body)
        
        # 2. Call Agentic Brain
        # SMS is stateless for now, so we pass empty history
        reply_text = agent_service.process_utterance(body, [])
        
        # 3. Format for 2G compatibility (No special chars if possible)
        # We use a compact format to stay within 160 chars if possible
        header = "Swasthya Saathi: "
        full_reply = f"{header}{reply_text}"
        
        # 4. Truncate if too long (Twilio handles multiple segments, but 2G prefers 1-2)
        if len(full_reply) > 320:
            full_reply = full_reply[:317] + "..."

        # 5. Send back
        success = send_sms(from_phone, full_reply)
        if success:
            logger.info(f"✅ SMS Agent replied to {from_phone}")
        else:
            logger.error(f"❌ SMS Agent failed to send reply to {from_phone}")

    except Exception as e:
        logger.error(f"SMS Agent processing error: {e}")
        send_sms(from_phone, "Sorry, system heavy hai. Pls call +12183535929 for AI voice help.")
