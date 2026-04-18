"""routers/language.py — /api/v1/language/* endpoints"""
from fastapi import APIRouter
from pydantic import BaseModel
from services.translate_service import translate_text, detect_language

router = APIRouter()


class TranslateRequest(BaseModel):
    text: str
    source_language: str = "en"
    target_language: str = "hi"


@router.post("/translate")
async def translate(request: TranslateRequest):
    """Translate text between English, Hindi, Marathi, Tamil."""
    translated = translate_text(request.text, request.source_language, request.target_language)
    return {
        "original": request.text,
        "translated": translated,
        "source_language": request.source_language,
        "target_language": request.target_language,
    }


@router.post("/detect")
async def detect(body: dict):
    """Detect language of input text."""
    text = body.get("text", "")
    lang = detect_language(text)
    return {"language": lang, "text": text}
