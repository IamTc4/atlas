"""
services/sms_service.py — Production SMS via Twilio (replaces Textbelt)
Twilio free trial: $15 credit (~1000 SMS), then ₹0.50/SMS approx.
Fallback: Textbelt (1/day free) if Twilio not configured.
"""

import os
import logging
from typing import Optional

logger = logging.getLogger("sms_service")

TWILIO_SID   = os.getenv("TWILIO_ACCOUNT_SID", "")
TWILIO_TOKEN = os.getenv("TWILIO_AUTH_TOKEN", "")
TWILIO_FROM  = os.getenv("TWILIO_FROM_NUMBER", "")


def send_sms(to_number: str, message: str) -> dict:
    """
    Send SMS. Tries Twilio first, falls back to Textbelt.
    to_number: Indian mobile in format +91XXXXXXXXXX or 10-digit
    """
    # Normalize to E.164
    phone = _normalize_phone(to_number)
    if not phone:
        return {"success": False, "error": "Invalid phone number"}

    # Truncate to 160 chars for SMS
    msg = message[:160]

    # Try Twilio
    if TWILIO_SID and TWILIO_TOKEN and TWILIO_FROM and not TWILIO_SID.startswith("AC_your"):
        return _send_twilio(phone, msg)

    # Fallback: Textbelt (1/day free)
    return _send_textbelt(phone, msg)


def send_entitlement_sms(
    phone: str,
    name: str,
    schemes: list,
    facility: Optional[dict],
    language: str = "hi",
) -> dict:
    """Send formatted entitlement summary SMS."""
    if language == "hi":
        lines = [f"Swasthya Saathi: Namaste {name}!"]
        lines.append(f"Aap {len(schemes)} yojanaon ke patr hain:")
        for s in schemes[:3]:
            lines.append(f"- {s.get('name_local') or s.get('name', '')}")
        if facility:
            lines.append(f"Najdiki PHC: {facility.get('name')} {facility.get('distance_km')}km")
        lines.append("Aur jaankari: 104 par call karein.")
    elif language == "mr":
        lines = [f"Swasthya Saathi: Namaskar {name}!"]
        lines.append(f"Tumhi {len(schemes)} yojanancha labh gheu shakta:")
        for s in schemes[:3]:
            lines.append(f"- {s.get('name_local') or s.get('name', '')}")
        if facility:
            lines.append(f"Najika: {facility.get('name')} {facility.get('distance_km')}km")
        lines.append("Mahiti: 104 var call kara.")
    elif language == "ta":
        lines = [f"Swasthya Saathi: Vanakkam {name}!"]
        lines.append(f"Neengal {len(schemes)} thittangalukku thaguthiyanavar:")
        for s in schemes[:3]:
            lines.append(f"- {s.get('name_local') or s.get('name', '')}")
        if facility:
            lines.append(f"Arugil: {facility.get('name')} {facility.get('distance_km')}km")
        lines.append("Maeludhavi: 104 call seyyungal.")
    else:
        lines = [f"Swasthya Saathi: Hello {name}!"]
        lines.append(f"You qualify for {len(schemes)} health schemes:")
        for s in schemes[:3]:
            lines.append(f"- {s.get('name_local') or s.get('name', '')}")
        if facility:
            lines.append(f"Nearest: {facility.get('name')} {facility.get('distance_km')}km")
        lines.append("Info: Call 104.")

    message = "\n".join(lines)
    return send_sms(phone, message)


# ── Twilio ────────────────────────────────────────────────────────────────────
def _send_twilio(phone: str, message: str) -> dict:
    try:
        from twilio.rest import Client
        client = Client(TWILIO_SID, TWILIO_TOKEN)
        msg = client.messages.create(
            body=message,
            from_=TWILIO_FROM,
            to=phone,
        )
        logger.info(f"Twilio SMS sent: {msg.sid} to {phone[-4:]}")
        return {"success": True, "provider": "twilio", "sid": msg.sid}
    except Exception as e:
        logger.error(f"Twilio failed: {e}. Falling back to Textbelt.")
        return _send_textbelt(phone, message)


# ── Textbelt fallback ─────────────────────────────────────────────────────────
def _send_textbelt(phone: str, message: str) -> dict:
    try:
        import httpx
        resp = httpx.post(
            "https://textbelt.com/text",
            data={"phone": phone, "message": message, "key": "textbelt"},
            timeout=10,
        )
        data = resp.json()
        if data.get("success"):
            logger.info(f"Textbelt SMS sent to {phone[-4:]}")
            return {"success": True, "provider": "textbelt"}
        else:
            logger.warning(f"Textbelt failed: {data.get('error')}")
            return {"success": False, "provider": "textbelt", "error": data.get("error")}
    except Exception as e:
        logger.error(f"All SMS providers failed: {e}")
        return {"success": False, "error": str(e)}


# ── Phone normalization ───────────────────────────────────────────────────────
def _normalize_phone(phone: str) -> Optional[str]:
    """
    Convert any Indian phone format to E.164 (+91XXXXXXXXXX).
    Handles: "7021...", "07021...", "917021...", "+917021..."
    """
    if not phone:
        return None
    
    # Strip all non-numeric characters
    digits = "".join(c for c in str(phone) if c.isdigit())
    
    # 1. Standard 10-digit Indian mobile
    if len(digits) == 10:
        return f"+91{digits}"
    
    # 2. 11 digits starting with 0 (e.g., 07021...)
    if len(digits) == 11 and digits.startswith("0"):
        return f"+91{digits[1:]}"
    
    # 3. 12 digits starting with 91 (e.g., 917021...)
    if len(digits) == 12 and digits.startswith("91"):
        return f"+{digits}"
    
    # 4. Already has country code + something else? 
    # If it's already 13 digits (like +91...), just return with +
    if len(digits) == 12:
         return f"+{digits}"
    
    if len(digits) > 10 and digits.startswith("91"):
        return f"+{digits}"

    # Fallback: if it's 10 digits but we didn't catch it
    if len(digits) >= 10:
        return f"+91{digits[-10:]}"

    return None
