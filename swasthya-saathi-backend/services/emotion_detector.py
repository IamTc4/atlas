"""
services/emotion_detector.py — Audio emotion + urgency detection
Analyses voice features (energy, pitch variance, speech rate) to detect
stress/urgency and trigger emergency escalation when thresholds exceeded.
No external ML model required — pure signal processing with librosa.
"""

import os
import tempfile
import logging
from typing import Optional

logger = logging.getLogger(__name__)

# Emergency keywords (Hindi, Marathi, Tamil, English)
EMERGENCY_KEYWORDS = [
    # Hindi / Marathi
    "khoon", "raktasrav", "dard", "bahut dard", "tez dard", "behosh",
    "gir gaya", "gir gayi", "chakkar", "ulti", "madat karo", "bachao",
    "emergency", "ambulance", "prasav", "bacha", "peeda",
    # Tamil
    "irattam", "vali", "mokku", "udhavi", "avasaram",
    # English
    "bleeding", "pain", "severe", "unconscious", "fainted", "help",
    "emergency", "baby", "labour", "labor", "convulsion", "seizure",
]


class EmotionDetector:
    """
    Detects stress/urgency from voice audio using signal features.
    Falls back to keyword-only detection if librosa is unavailable.
    """

    # Thresholds calibrated for rural Indian speech patterns
    ENERGY_THRESHOLD = 0.12     # High RMS → raised voice
    PITCH_STD_THRESHOLD = 55    # High variability → stress
    SPEECH_RATE_THRESHOLD = 4.2 # words/sec → rapid speech

    URGENCY_HIGH = 0.70   # → trigger emergency
    URGENCY_MEDIUM = 0.35 # → heightened concern

    def analyse(
        self,
        transcript: str,
        audio_path: Optional[str] = None,
        session_id: Optional[str] = None,
    ) -> dict:
        """
        Main entry point. Returns emotion analysis dict.
        audio_path: path to WAV/MP3 file (optional — transcript alone works).
        """
        urgency_score = 0.0
        triggers = []
        audio_features = {"pitch": 0.0, "energy": 0.0, "speechRate": 0.0}

        # ── 1. Keyword detection (always available) ────────────────────
        text_lower = transcript.lower()
        keyword_hits = [kw for kw in EMERGENCY_KEYWORDS if kw in text_lower]
        if keyword_hits:
            urgency_score += min(0.55, 0.15 * len(keyword_hits))
            triggers.append(f"EMERGENCY_KEYWORDS: {', '.join(keyword_hits[:3])}")

        # ── 2. Audio signal analysis (if librosa available + file given) ─
        if audio_path and os.path.exists(audio_path):
            audio_features = self._analyse_audio(audio_path, transcript)
            if audio_features["energy"] > self.ENERGY_THRESHOLD:
                urgency_score += 0.20
                triggers.append("HIGH_ENERGY")
            if audio_features["pitchStd"] > self.PITCH_STD_THRESHOLD:
                urgency_score += 0.15
                triggers.append("PITCH_VARIABILITY")
            if audio_features["speechRate"] > self.SPEECH_RATE_THRESHOLD:
                urgency_score += 0.10
                triggers.append("RAPID_SPEECH")

        urgency_score = min(1.0, urgency_score)
        triggered_emergency = urgency_score >= self.URGENCY_HIGH
        stress_level = (
            "HIGH" if urgency_score >= self.URGENCY_HIGH
            else "MEDIUM" if urgency_score >= self.URGENCY_MEDIUM
            else "LOW"
        )
        sentiment = "anxious" if urgency_score > 0.4 else "calm"

        result = {
            "urgencyScore": round(urgency_score, 3),
            "stressLevel": stress_level,
            "sentiment": sentiment,
            "triggeredEmergency": triggered_emergency,
            "triggers": triggers,
            "keywordsDetected": keyword_hits,
            "audioFeatures": audio_features,
        }

        # Persist to Firestore if session given
        if session_id:
            try:
                from firebase_config import update_session_emotion
                update_session_emotion(session_id, result)
            except Exception:
                pass

        if triggered_emergency:
            logger.warning(
                f"🚨 EMERGENCY detected (score={urgency_score:.2f}) "
                f"session={session_id} triggers={triggers}"
            )

        return result

    def _analyse_audio(self, audio_path: str, transcript: str) -> dict:
        """Extract audio features using librosa. Returns safe defaults on error."""
        defaults = {"pitch": 0.0, "pitchStd": 0.0, "energy": 0.0, "speechRate": 0.0}
        try:
            import numpy as np
            import librosa

            y, sr = librosa.load(audio_path, sr=16000, mono=True)
            duration = len(y) / sr if sr > 0 else 1.0

            # RMS energy
            rms = librosa.feature.rms(y=y)[0]
            mean_energy = float(np.mean(rms))

            # Pitch
            pitches, magnitudes = librosa.piptrack(y=y, sr=sr)
            pitch_vals = pitches[pitches > 50]  # ignore sub-50Hz noise
            mean_pitch = float(np.mean(pitch_vals)) if len(pitch_vals) > 0 else 0.0
            pitch_std = float(np.std(pitch_vals)) if len(pitch_vals) > 0 else 0.0

            # Speech rate (rough: word count / duration)
            word_count = len(transcript.split())
            speech_rate = word_count / duration if duration > 0 else 0.0

            return {
                "pitch": round(mean_pitch, 1),
                "pitchStd": round(pitch_std, 1),
                "energy": round(mean_energy, 4),
                "speechRate": round(speech_rate, 2),
            }

        except ImportError:
            logger.debug("librosa not installed — skipping audio analysis")
            return defaults
        except Exception as e:
            logger.warning(f"Audio analysis error: {e}")
            return defaults

    @staticmethod
    def get_response_tone(urgency_score: float) -> dict:
        """Returns suggested TTS adjustments based on detected urgency."""
        if urgency_score >= 0.7:
            return {"speechRate": 0.65, "pitch": 1.15, "pause_ms": 200}
        elif urgency_score >= 0.35:
            return {"speechRate": 0.55, "pitch": 1.05, "pause_ms": 150}
        else:
            return {"speechRate": 0.50, "pitch": 1.0, "pause_ms": 100}


# Module-level singleton
emotion_detector = EmotionDetector()
