"""
services/acoustic_analysis.py — Acoustic Biomarker Stress & Emotion Detection
Extracts MFCC, pitch, and RMS energy from audio to detect vocal stress/distress.
Architecture: Heuristic classifier scaffold (CNN-BiLSTM training data pipeline ready).
"""

import logging
import io
import numpy as np
from typing import Dict

logger = logging.getLogger("acoustic_analysis")

try:
    import librosa
    LIBROSA_AVAILABLE = True
except ImportError:
    LIBROSA_AVAILABLE = False
    logger.warning("⚠️ librosa not installed. Acoustic analysis will be disabled.")


# ── Thresholds derived from literature on vocal stress detection ──────────────
STRESS_THRESHOLDS = {
    "pitch_mean_hz":   {"high": 280, "low": 80},   # elevated pitch → panic/distress
    "rms_energy":      {"high": 0.15},              # high energy → shouting/panic
    "mfcc_variance":   {"high": 500},               # high spectral variance → emotional voice
    "zero_cross_rate": {"high": 0.25},              # high ZCR → agitation
}


class AcousticAnalysisService:
    def __init__(self):
        self.available = LIBROSA_AVAILABLE
        if self.available:
            logger.info("✅ Acoustic Analysis Service ready (librosa backend).")
        else:
            logger.warning("⚠️ Acoustic Analysis Service unavailable — librosa missing.")

    def analyse_bytes(self, audio_bytes: bytes, sr: int = 16000) -> Dict:
        """
        Analyse raw PCM/WAV bytes and return stress biomarker results.
        audio_bytes: raw audio data (WAV format preferred)
        sr: target sample rate (16kHz for telephony)
        """
        if not self.available:
            return {"error": "librosa not available", "triggered_emergency": False}

        try:
            y, sr = librosa.load(io.BytesIO(audio_bytes), sr=sr, mono=True)
            return self._extract_and_classify(y, sr)
        except Exception as e:
            logger.error(f"Acoustic analysis failed: {e}")
            return {"error": str(e), "triggered_emergency": False}

    def analyse_transcript_proxy(self, transcript: str) -> Dict:
        """
        Proxy stress estimation when audio bytes are unavailable (text-only IVR).
        Uses linguistic stress markers and exclamation patterns as a fallback.
        """
        stress_words = [
            "help", "emergency", "dying", "pain", "bleeding",
            "madad", "bachao", "dard", "khoon", "marjaana"
        ]
        text_lower = transcript.lower()
        hits = sum(1 for w in stress_words if w in text_lower)
        has_exclamation = transcript.count("!") >= 2
        all_caps_ratio = sum(1 for c in transcript if c.isupper()) / max(len(transcript), 1)

        stress_score = min((hits * 0.25) + (0.3 if has_exclamation else 0) + (all_caps_ratio * 0.5), 1.0)

        return {
            "method": "text_proxy",
            "stress_score": round(stress_score, 3),
            "triggered_emergency": stress_score >= 0.5,
            "biomarkers": {"stress_words_found": hits},
            "recommendation": "Escalate to emergency" if stress_score >= 0.5 else "Normal",
        }

    def _extract_and_classify(self, y: np.ndarray, sr: int) -> Dict:
        """Extract acoustic features and apply heuristic classification."""
        # MFCCs (13 coefficients)
        mfccs        = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=13)
        mfcc_mean    = mfccs.mean(axis=1).tolist()
        mfcc_var     = float(mfccs.var())

        # Pitch (fundamental frequency via pyin)
        try:
            f0, voiced_flag, _ = librosa.pyin(y, fmin=50, fmax=500, sr=sr)
            pitch_hz = float(np.nanmean(f0[voiced_flag])) if voiced_flag.any() else 0.0
        except Exception:
            pitch_hz = 0.0

        # Energy
        rms_energy      = float(librosa.feature.rms(y=y).mean())
        zero_cross_rate = float(librosa.feature.zero_crossing_rate(y).mean())

        # ── Heuristic stress classification ────────────────────────────────────
        stress_flags = []
        if pitch_hz > STRESS_THRESHOLDS["pitch_mean_hz"]["high"]:
            stress_flags.append(f"Elevated pitch ({pitch_hz:.0f} Hz)")
        if pitch_hz > 0 and pitch_hz < STRESS_THRESHOLDS["pitch_mean_hz"]["low"]:
            stress_flags.append(f"Abnormally low pitch ({pitch_hz:.0f} Hz)")
        if rms_energy > STRESS_THRESHOLDS["rms_energy"]["high"]:
            stress_flags.append(f"High vocal energy ({rms_energy:.3f})")
        if mfcc_var > STRESS_THRESHOLDS["mfcc_variance"]["high"]:
            stress_flags.append(f"High spectral variance ({mfcc_var:.0f})")
        if zero_cross_rate > STRESS_THRESHOLDS["zero_cross_rate"]["high"]:
            stress_flags.append(f"High zero-crossing rate ({zero_cross_rate:.3f})")

        stress_score = min(len(stress_flags) / 3.0, 1.0)
        triggered    = stress_score >= 0.5

        return {
            "method": "librosa_acoustic",
            "stress_score": round(stress_score, 3),
            "triggered_emergency": triggered,
            "biomarkers": {
                "pitch_hz":        round(pitch_hz, 2),
                "rms_energy":      round(rms_energy, 4),
                "mfcc_variance":   round(mfcc_var, 2),
                "zero_cross_rate": round(zero_cross_rate, 4),
                "mfcc_mean":       [round(v, 3) for v in mfcc_mean],
            },
            "stress_flags": stress_flags,
            "recommendation": (
                "🚨 SOS — Route to emergency dispatch immediately."
                if triggered else
                "Normal vocal biomarkers detected."
            ),
        }


acoustic_service = AcousticAnalysisService()
