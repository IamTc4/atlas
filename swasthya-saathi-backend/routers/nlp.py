"""routers/nlp.py — /api/v1/nlp/* endpoints"""
from fastapi import APIRouter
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
    from services.local_agent_service import local_agent_service
    
    if request.offline_mode:
        response = local_agent_service.process_utterance(request.text)
        return {"intent": "offline_query", "agent_response": response, "is_agentic": True}

    result = parse_utterance(request.text, request.mode)
    return result


@router.post("/detect-language")
async def detect_lang(request: DetectLanguageRequest):
    """Detect language of text input."""
    lang = detect_language(request.text)
    return {"language": lang, "text": request.text}
