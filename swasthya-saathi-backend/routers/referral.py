"""
routers/referral.py — /api/v1/referral/* endpoints
Handles referral slip generation called by Flutter WorkerFlowPage.
"""
import uuid
from datetime import datetime, timezone
from fastapi import APIRouter
from pydantic import BaseModel
from typing import Optional, Dict, Any

router = APIRouter()


class ReferralGenerateRequest(BaseModel):
    patient_name:       Optional[str]       = "Patient"
    patient_age:        Optional[int]       = None
    vitals:             Optional[Dict[str, Any]] = None
    cdss_result:        Optional[Dict[str, Any]] = None
    referring_facility: Optional[str]       = "PHC"
    destination_facility: Optional[str]     = "CHC"
    worker_name:        Optional[str]       = "ANM"
    language:           str                 = "en"


@router.post("/generate", summary="Generate Referral Slip (Flutter WorkerFlowPage)")
async def generate_referral(req: ReferralGenerateRequest):
    """
    Flutter WorkerFlowPage calls POST /api/v1/referral/generate.
    Returns referral_id so the worker can track/share the referral.
    pdf_base64 is included as empty string for now; swap with pdf_service when ready.
    """
    referral_id = f"REF-{str(uuid.uuid4())[:8].upper()}"
    now         = datetime.now(timezone.utc).isoformat()

    risk_level  = (req.cdss_result or {}).get("risk_level", "UNKNOWN")
    destination = req.destination_facility \
                  or (req.cdss_result or {}).get("referral_recommendation", {}).get("destination", "CHC")

    # Try to generate PDF if pdf_service is available
    pdf_b64 = ""
    try:
        from services.pdf_service import generate_referral_pdf
        pdf_b64 = generate_referral_pdf(
            patient_name=req.patient_name or "Patient",
            patient_age=req.patient_age,
            vitals=req.vitals or {},
            cdss_result=req.cdss_result or {},
            referring_facility=req.referring_facility or "PHC",
            destination=destination,
            worker_name=req.worker_name or "ANM",
            language=req.language,
        ) or ""
    except Exception:
        pass  # pdf_service may not be available; referral_id is still returned

    return {
        "referral_id":          referral_id,
        "patient_name":         req.patient_name,
        "risk_level":           risk_level,
        "destination":          destination,
        "referring_facility":   req.referring_facility,
        "worker_name":          req.worker_name,
        "created_at":           now,
        "pdf_base64":           pdf_b64,
        "status":               "GENERATED",
    }
