"""
routers/sms_webhook.py — Twilio SMS Webhook for 2G Agentic AI
"""

from fastapi import APIRouter, Request, Form
from fastapi.responses import PlainTextResponse
from services.sms_agent_handler import handle_incoming_sms
import logging

logger = logging.getLogger("sms_webhook")
router = APIRouter()

@router.post("/incoming")
async def incoming_sms(
    From: str = Form(...),
    Body: str = Form(""),
):
    """
    Twilio SMS Webhook. 
    Point Twilio 'A MESSAGE COMES IN' URL to: https://your-server.com/api/v1/sms/incoming
    """
    logger.info(f"📲 SMS Webhook hit from {From}")
    
    # Process asynchronously to respond to Twilio quickly
    # but for simplicity in hackathon, we call it directly
    handle_incoming_sms(From, Body)
    
    # Return empty response (we'll send the reply via REST API in the handler)
    return PlainTextResponse("")
