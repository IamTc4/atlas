"""routers/schemes.py — /api/v1/schemes/* endpoints"""
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session
from typing import Optional
from database import get_db, Scheme
from models.citizen import SchemeMatchRequest, SchemeMatchResponse
from services.scheme_service import match_schemes, get_summary_text

router = APIRouter()


@router.post("/match")
async def match_citizen_schemes(request: SchemeMatchRequest, db: Session = Depends(get_db)):
    """Match citizen profile to eligible government health schemes.
    Returns language-keyed fields (name_en/name_hi/benefit_hi/enrollment_steps_hi etc.)
    that the Flutter CitizenFlowPage _schemeCard() widget reads directly.
    """
    # Exclude alias fields and non-profile keys so eligibility lambdas get clean data
    profile = request.model_dump(exclude={"language", "is_pregnant", "income_bpl"})
    schemes = match_schemes(profile, request.language, db)
    summary = get_summary_text(schemes, request.language)
    return {
        "schemes":          schemes,
        "total_found":      len(schemes),
        "citizen_language": request.language,
        "summary_text":     summary,
    }



@router.get("/list")
async def list_schemes(db: Session = Depends(get_db)):
    """Full scheme list for offline caching by ground machine."""
    schemes = db.query(Scheme).all()
    return [
        {
            "id": s.id,
            "name_en": s.name_en,
            "name_hi": s.name_hi,
            "name_mr": s.name_mr,
            "eligibility_rules": s.eligibility_rules,
            "documents_required": s.documents_required,
            "website": s.website,
        }
        for s in schemes
    ]


@router.get("/{scheme_id}/steps")
async def get_scheme_steps(scheme_id: str, language: str = "en", db: Session = Depends(get_db)):
    """Get step-by-step enrollment instructions for a scheme."""
    scheme = db.query(Scheme).filter(Scheme.id == scheme_id).first()
    if not scheme:
        raise HTTPException(404, f"Scheme {scheme_id} not found")
    steps_field = f"enrollment_steps_{language}"
    steps = getattr(scheme, steps_field, None) or scheme.enrollment_steps_en or []
    return {
        "scheme_id": scheme_id,
        "name": getattr(scheme, f"name_{language}", scheme.name_en),
        "language": language,
        "steps": steps,
    }


# ── Semantic RAG Matching ─────────────────────────────────────────────────────

class SemanticMatchRequest(BaseModel):
    free_text:       Optional[str] = None   # e.g. "I am a pregnant farmer and need help"
    name:            Optional[str] = None
    age:             Optional[int] = None
    occupation:      Optional[str] = None
    income_category: Optional[str] = None   # "bpl" | "low" | "medium"
    health_concern:  Optional[str] = None
    district:        Optional[str] = None
    state:           Optional[str] = None
    language:        str = "en"
    top_k:           int = 5


@router.post("/match-semantic", summary="Semantic Scheme Matching (Sentence Transformers + RAG)")
async def match_semantic(req: SemanticMatchRequest):
    """
    Natural-language semantic scheme matching powered by all-MiniLM-L6-v2.
    Send an unstructured query like 'I am a pregnant farmer and need financial help'
    and receive schemes ranked by vector cosine similarity — no dropdown menus needed.
    """
    from services.semantic_scheme_service import semantic_scheme_service

    profile = req.model_dump(exclude={"language", "top_k"})
    results = semantic_scheme_service.match(profile, language=req.language, top_k=req.top_k)

    if not results:
        return {
            "schemes": [],
            "total_found": 0,
            "note": "Semantic index not ready or no schemes in DB. Try /api/v1/scraper/run first.",
        }

    return {
        "schemes": results,
        "total_found": len(results),
        "query_profile": profile,
        "matching_method": "sentence-transformers/all-MiniLM-L6-v2 + cosine similarity",
    }
