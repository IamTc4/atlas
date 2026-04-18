"""
services/tts_service.py — Text-to-Speech Service
Primary: gTTS (online). Fallback: pyttsx3 (offline).
Returns base64-encoded MP3 bytes.
"""

import io
import base64
import logging
import tempfile
import os

logger = logging.getLogger("tts_service")

LANG_MAP = {
    "hi": "hi",    # Hindi
    "mr": "mr",    # Marathi
    "en": "en",    # English
    "ta": "ta",    # Tamil
}


def synthesize_speech(text: str, language: str = "hi") -> dict:
    """
    Convert text to speech. Returns base64 MP3.
    Tries gTTS first; falls back to pyttsx3 if gTTS fails.
    """
    lang_code = LANG_MAP.get(language, "hi")

    # Try gTTS (requires internet)
    try:
        return _gtts_synthesize(text, lang_code)
    except Exception as e:
        logger.warning(f"gTTS failed ({e}), trying pyttsx3 fallback")

    # Fallback: pyttsx3 (offline, English only usually)
    try:
        return _pyttsx3_synthesize(text)
    except Exception as e:
        logger.error(f"pyttsx3 also failed: {e}")
        # Last resort: empty audio
        return {
            "audio_base64": "",
            "format": "mp3",
            "duration_estimate_sec": 0,
            "error": "TTS unavailable"
        }


def _gtts_synthesize(text: str, lang_code: str) -> dict:
    from gtts import gTTS
    tts = gTTS(text=text, lang=lang_code, slow=False)
    buf = io.BytesIO()
    tts.write_to_fp(buf)
    audio_bytes = buf.getvalue()
    audio_b64 = base64.b64encode(audio_bytes).decode("utf-8")
    # Estimate 130 words per minute
    word_count = len(text.split())
    duration_est = round(word_count / 130 * 60, 1)
    return {
        "audio_base64": audio_b64,
        "format": "mp3",
        "duration_estimate_sec": duration_est,
        "backend": "gtts",
    }


def _pyttsx3_synthesize(text: str) -> dict:
    import pyttsx3
    engine = pyttsx3.init()
    engine.setProperty("rate", 140)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        tmp_path = tmp.name
    try:
        engine.save_to_file(text, tmp_path)
        engine.runAndWait()
        with open(tmp_path, "rb") as f:
            audio_bytes = f.read()
        audio_b64 = base64.b64encode(audio_bytes).decode("utf-8")
        return {
            "audio_base64": audio_b64,
            "format": "wav",
            "duration_estimate_sec": len(text.split()) / 130 * 60,
            "backend": "pyttsx3",
        }
    finally:
        os.unlink(tmp_path)
