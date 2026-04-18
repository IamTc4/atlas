"""routers/speech.py — /api/v1/speech/* endpoints"""
from fastapi import APIRouter, UploadFile, File, HTTPException
from pydantic import BaseModel
from services.whisper_service import transcribe_audio
from services.tts_service import synthesize_speech

router = APIRouter()


class TTSRequest(BaseModel):
    text: str
    language: str = "hi"


@router.post("/transcribe")
async def transcribe(audio: UploadFile = File(...)):
    """Transcribe audio file to text. Supports Hindi, Marathi, English, Tamil."""
    content = await audio.read()
    if not content:
        raise HTTPException(400, "Empty audio file")
    try:
        result = transcribe_audio(content, filename=audio.filename or "audio.webm")
        return result
    except Exception as e:
        raise HTTPException(500, f"Transcription failed: {str(e)}")


@router.post("/tts")
async def text_to_speech(request: TTSRequest):
    """Convert text to speech audio (base64 MP3)."""
    if not request.text.strip():
        raise HTTPException(400, "Empty text")
    result = synthesize_speech(request.text, request.language)
    return result
