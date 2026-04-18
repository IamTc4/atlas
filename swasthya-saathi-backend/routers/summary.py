"""
routers/summary.py — /api/v1/summary/* endpoints
Handles generation and public viewing of entitlement summaries.
"""
import os
import uuid
import base64
import logging
from fastapi import APIRouter, HTTPException
from fastapi.responses import FileResponse
from services.pdf_service import generate_entitlement_pdf, generate_whatsapp_text
from config import BASE_DIR

logger = logging.getLogger("summary")
router = APIRouter()


# Directory for persisted summaries
SUMMARIES_DIR = os.path.join(BASE_DIR, "static", "summaries")
os.makedirs(SUMMARIES_DIR, exist_ok=True)

@router.post("/generate")
async def generate_summary(request: dict):
    """Generate printable entitlement PDF and save it for sharing.
    Accepts a flexible dict so Flutter can send raw scheme objects without
    strict Pydantic field validation. Expected keys:
      citizen_profile (dict), schemes (list), nearest_facility (dict|null), language (str)
    """
    profile       = request.get("citizen_profile") or {}
    schemes_raw   = request.get("schemes") or []
    facility_raw  = request.get("nearest_facility")
    language      = request.get("language", "hi")

    citizen_name = profile.get("name") or "Beneficiary"
    district     = profile.get("district") or ""

    # Generate PDF bytes (base64)
    pdf_b64 = ""
    try:
        pdf_b64 = generate_entitlement_pdf(
            citizen_name=citizen_name,
            schemes=schemes_raw,
            facility=facility_raw,
            language=language,
            district=district,
        ) or ""
    except Exception as e:
        logger.warning(f"PDF generation error: {e}")

    # Save to disk for sharing
    summary_id  = str(uuid.uuid4())[:8]
    if pdf_b64:
        file_path = os.path.join(SUMMARIES_DIR, f"{summary_id}.pdf")
        try:
            with open(file_path, "wb") as f:
                f.write(base64.b64decode(pdf_b64))
        except Exception as e:
            logger.warning(f"PDF save error: {e}")

    wa_text = generate_whatsapp_text(schemes_raw, facility_raw, language)

    public_url = os.getenv("PUBLIC_BASE_URL", "http://localhost:8000")
    view_url   = f"{public_url}/api/v1/summary/view/{summary_id}"

    return {
        "summary_id":    summary_id,
        "pdf_base64":    pdf_b64,
        "whatsapp_text": wa_text,
        "view_url":      view_url,
        "language":      language,
    }


@router.get("/view/{summary_id}")
async def view_summary(summary_id: str):
    """Serve the generated PDF summary publicly."""
    file_path = os.path.join(SUMMARIES_DIR, f"{summary_id}.pdf")
    if not os.path.exists(file_path):
        raise HTTPException(status_code=404, detail="Summary not found")
    
    return FileResponse(
        file_path, 
        media_type="application/pdf", 
        filename=f"health_entitlement_{summary_id}.pdf"
    )
