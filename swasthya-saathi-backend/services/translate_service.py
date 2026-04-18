"""
services/translate_service.py — Translation Service
Primary: googletrans. Fallback: pre-translated clinical dictionary.
"""

import logging
from typing import Optional

logger = logging.getLogger("translate_service")

# Pre-translated clinical phrases for offline fallback
FALLBACK_TRANSLATIONS = {
    ("en", "hi"): {
        "Refer immediately": "तुरंत रेफर करें",
        "High risk": "उच्च जोखिम",
        "Monitor closely": "नजदीकी निगरानी करें",
        "Blood pressure is high": "रक्तचाप अधिक है",
        "Routine care": "नियमित देखभाल",
        "Low risk": "कम जोखिम",
        "Consult doctor": "डॉक्टर से सलाह लें",
    },
    ("en", "mr"): {
        "Refer immediately": "तत्काळ रेफर करा",
        "High risk": "उच्च धोका",
        "Monitor closely": "जवळून निरीक्षण करा",
        "Blood pressure is high": "रक्तदाब जास्त आहे",
        "Routine care": "नियमित काळजी",
        "Low risk": "कमी धोका",
        "Consult doctor": "डॉक्टरांचा सल्ला घ्या",
    },
}


def translate_text(text: str, source_lang: str, target_lang: str) -> str:
    """
    Translate text between languages.
    Tries googletrans first; falls back to dictionary lookup.
    """
    if source_lang == target_lang:
        return text

    # Try googletrans
    try:
        from googletrans import Translator
        translator = Translator()
        result = translator.translate(text, src=source_lang, dest=target_lang)
        return result.text
    except Exception as e:
        logger.warning(f"googletrans failed: {e}. Trying fallback dict.")

    # Fallback: dictionary lookup
    key = (source_lang, target_lang)
    fallback = FALLBACK_TRANSLATIONS.get(key, {})
    if text in fallback:
        return fallback[text]

    logger.warning(f"No translation found for '{text}' ({source_lang}→{target_lang})")
    return text  # Return original if all else fails


def detect_language(text: str) -> str:
    """Detect language code from text using googletrans."""
    try:
        from googletrans import Translator
        translator = Translator()
        detected = translator.detect(text)
        return detected.lang
    except Exception:
        from services.whisper_service import detect_language_from_text
        return detect_language_from_text(text)
