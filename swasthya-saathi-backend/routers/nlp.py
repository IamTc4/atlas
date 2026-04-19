"""routers/nlp.py — /api/v1/nlp/* endpoints"""
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional
from services.nlp_service import parse_utterance
from services.translate_service import detect_language

router = APIRouter()


class ParseRequest(BaseModel):
    text: str
    mode: str = "citizen"   # "citizen" | "worker"
    language: Optional[str] = None
    offline_mode: bool = False


class DetectLanguageRequest(BaseModel):
    text: str


@router.post("/parse")
async def parse_text(request: ParseRequest):
    """Extract intent and entities from citizen/worker utterance."""

    if request.offline_mode:
        from services.local_agent_service import local_agent_service

        try:
            # process_utterance() returns a plain str — use it directly
            answer: str = local_agent_service.process_utterance(request.text)
        except Exception as e:
            raise HTTPException(status_code=500, detail=f"Local agent error: {str(e)}")

        return {
            "intent": "offline_query",
            "answer": answer,          # ✅ plain string, ready to display
            "is_agentic": True,
        }

    # --- Online path ---
    try:
        result = parse_utterance(request.text, request.mode)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"NLP service error: {str(e)}")

    return result


@router.post("/detect-language")
async def detect_lang(request: DetectLanguageRequest):
    """Detect language of text input."""
    try:
        lang = detect_language(request.text)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Language detection error: {str(e)}")

    return {"language": lang, "text": request.text}