"""
services/whisper_service.py — Whisper ASR Service
Loads model once at startup; transcribes audio in Hi/Mr/En/Ta.
"""

import io
import os
import tempfile
import logging
from typing import Optional

logger = logging.getLogger("whisper_service")

_whisper_model = None


def get_whisper_model():
    """Singleton: load model once, reuse forever."""
    global _whisper_model
    if _whisper_model is None:
        import whisper
        from config import WHISPER_MODEL_SIZE
        logger.info(f"Loading Whisper model: {WHISPER_MODEL_SIZE}...")
        _whisper_model = whisper.load_model(WHISPER_MODEL_SIZE)
        logger.info("Whisper model loaded ✅")
    return _whisper_model


def transcribe_audio(audio_bytes: bytes, filename: str = "audio.webm") -> dict:
    """
    Transcribe audio bytes to text.
    Returns: { transcript, language, confidence, duration_sec }
    """
    model = get_whisper_model()

    # Write to temp file (Whisper needs a file path)
    suffix = os.path.splitext(filename)[-1] or ".webm"
    with tempfile.NamedTemporaryFile(suffix=suffix, delete=False) as tmp:
        tmp.write(audio_bytes)
        tmp_path = tmp.name

    try:
        result = model.transcribe(
            tmp_path,
            language=None,          # auto-detect
            task="transcribe",
            fp16=False,             # CPU-safe
            verbose=False,
        )
        transcript = result.get("text", "").strip()
        detected_lang = result.get("language", "hi")

        # Estimate confidence from segment avg_logprob
        segments = result.get("segments", [])
        if segments:
            avg_logprob = sum(s.get("avg_logprob", -1) for s in segments) / len(segments)
            confidence = round(min(1.0, max(0.0, (avg_logprob + 1.0))), 2)
            duration = segments[-1].get("end", 0.0)
        else:
            confidence = 0.7
            duration = 0.0

        return {
            "transcript": transcript,
            "language": detected_lang,
            "confidence": confidence,
            "duration_sec": round(duration, 1),
        }
    finally:
        os.unlink(tmp_path)


def detect_language_from_text(text: str) -> str:
    """
    Simple heuristic language detection from text.
    Returns ISO code: 'hi', 'mr', 'ta', 'en'
    """
    # Devanagari: Hindi and Marathi
    devanagari_count = sum(1 for c in text if '\u0900' <= c <= '\u097f')
    tamil_count = sum(1 for c in text if '\u0b80' <= c <= '\u0bff')

    total = len(text)
    if total == 0:
        return "en"
    if tamil_count / total > 0.3:
        return "ta"
    if devanagari_count / total > 0.3:
        # Distinguish Hindi vs Marathi by Marathi-specific words
        marathi_markers = ["आहे", "आहेत", "नाही", "हे", "ती", "तो", "मला", "आम", "काय"]
        if any(m in text for m in marathi_markers):
            return "mr"
        return "hi"
    return "en"
