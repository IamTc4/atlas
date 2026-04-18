"""
routers/voice_token.py — Token Generator for Twilio Browser Client
Provides secure JWT tokens for WebRTC calling.
"""

import os
from fastapi import APIRouter, HTTPException
from twilio.jwt.access_token import AccessToken
from twilio.jwt.access_token.grants import VoiceGrant
import logging

logger = logging.getLogger("voice_token")
router = APIRouter()

@router.get("/token")
async def get_voice_token():
    """Generates a Twilio Access Token for the browser client."""
    account_sid = os.getenv("TWILIO_ACCOUNT_SID")
    api_key = os.getenv("TWILIO_API_KEY_SID")
    api_secret = os.getenv("TWILIO_API_KEY_SECRET")
    app_sid = os.getenv("TWILIO_TWIML_APP_SID")

    if not all([account_sid, api_key, api_secret, app_sid]):
        logger.info("Twilio keys missing — enabling Simulation Mode for local testing.")
        return {"token": None, "identity": "visitor", "simulation_mode": True}

    try:
        # Create identity
        identity = "swasthya_saathi_demo_user"

        # Create access token
        token = AccessToken(
            account_sid,
            api_key,
            api_secret,
            identity=identity
        )

        # Create voice grant
        voice_grant = VoiceGrant(
            outgoing_application_sid=app_sid,
            incoming_allow=True # Allow the agent to call back to the browser
        )
        token.add_grant(voice_grant)

        return {
            "token": token.to_jwt(),
            "identity": identity
        }
    except Exception as e:
        logger.error(f"Error generating voice token: {e}")
        raise HTTPException(status_code=500, detail="Token generation failed")
