"""routers/escalate.py — /api/v1/escalate/* endpoints
PS11 → PS9 bridge: citizen navigator escalates high-risk symptoms to worker CDSS.
"""
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from typing import List, Optional
from sqlalchemy.orm import Session
from database import get_db, Escalation, generate_id

router = APIRouter()

HIGH_RISK_SYMPTOMS = [
    "bleeding", "raktasrav", "blood", "convulsion", "fit", "seizure",
    "unconscious", "behosh", "faint", "severe pain", "bahut dard",
    "liquor", "leaking", "pani aa raha", "reduced movement",
]


class EscalateRequest(BaseModel):
    citizen_data: dict
    transcript: Optional[str] = ""
    symptoms_mentioned: Optional[List[str]] = []
    language: str = "hi"


@router.post("/trigger")
async def trigger_escalation(request: EscalateRequest, db: Session = Depends(get_db)):
    """
    Citizen navigator triggers escalation when high-risk symptoms detected.
    Returns escalation_id + pre-filled CDSS fields.
    """
    text_lower = (request.transcript or "").lower()
    detected_symptoms = list(request.symptoms_mentioned or [])
    for kw in HIGH_RISK_SYMPTOMS:
        if kw in text_lower and kw not in detected_symptoms:
            detected_symptoms.append(kw)

    reason = f"Auto-detected high-risk keywords: {', '.join(detected_symptoms)}" if detected_symptoms \
        else "Manual escalation by health navigator"

    esc = Escalation(
        id=generate_id("ESC"),
        citizen_data=request.citizen_data,
        symptoms_reported=detected_symptoms,
        escalation_reason=reason,
        status="PENDING",
        created_at=datetime.now(timezone.utc),
    )
    db.add(esc)
    db.commit()

    # Pre-fill CDSS vitals from citizen data
    prefilled_vitals = {
        "bleeding": "bleeding" in detected_symptoms or "raktasrav" in detected_symptoms,
        "convulsions": any(s in detected_symptoms for s in ["convulsion", "fit", "seizure"]),
        "weeks_gestation": request.citizen_data.get("weeks_gestation"),
    }

    return {
        "escalation_id": esc.id,
        "status": "PENDING",
        "reason": reason,
        "prefilled_cdss_vitals": prefilled_vitals,
        "worker_alert": {
            "en": f"ALERT: Citizen navigator detected high-risk symptoms: {', '.join(detected_symptoms)}. Switch to Worker Mode and complete CDSS assessment.",
            "hi": f"चेतावनी: नागरिक नेविगेटर ने उच्च-जोखिम लक्षण पाए: {', '.join(detected_symptoms)}। वर्कर मोड में जाएं।",
        },
        "created_at": esc.created_at.isoformat(),
    }


@router.get("/{escalation_id}")
async def get_escalation(escalation_id: str, db: Session = Depends(get_db)):
    """Get escalation status (ground machine polls this)."""
    esc = db.query(Escalation).filter(Escalation.id == escalation_id).first()
    if not esc:
        raise HTTPException(404, "Escalation not found")
    return {
        "escalation_id": esc.id,
        "status": esc.status,
        "citizen_data": esc.citizen_data,
        "symptoms_reported": esc.symptoms_reported,
        "reason": esc.escalation_reason,
        "created_at": esc.created_at.isoformat(),
    }


@router.patch("/{escalation_id}/acknowledge")
async def acknowledge(escalation_id: str, db: Session = Depends(get_db)):
    esc = db.query(Escalation).filter(Escalation.id == escalation_id).first()
    if not esc:
        raise HTTPException(404, "Escalation not found")
    esc.status = "ACKNOWLEDGED"
    db.commit()
    return {"escalation_id": escalation_id, "status": "ACKNOWLEDGED"}
