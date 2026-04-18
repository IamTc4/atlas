"""
config.py — Swasthya Saathi AI Backend Configuration
Central place for all settings, paths, and constants.
"""

import os
from pathlib import Path

# ─── Base Paths ───────────────────────────────────────────────────────────────
BASE_DIR = Path(__file__).parent
DATA_DIR = BASE_DIR / "data"
ML_MODELS_DIR = BASE_DIR / "ml_models"

# ─── Database ─────────────────────────────────────────────────────────────────
DB_PATH = str(BASE_DIR / "swasthya_saathi.db")
DATABASE_URL = f"sqlite:///{DB_PATH}"

# ─── Whisper ASR ──────────────────────────────────────────────────────────────
# Options: "tiny", "small", "medium", "large"
# Recommendation: "small" for hackathon (fast, good enough for Hi/Mr/En)
WHISPER_MODEL_SIZE = os.getenv("WHISPER_MODEL", "small")

# ─── ML Risk Model ────────────────────────────────────────────────────────────
RISK_MODEL_PATH = str(ML_MODELS_DIR / "risk_model.pkl")
RISK_SCALER_PATH = str(ML_MODELS_DIR / "risk_scaler.pkl")

# ─── Languages ────────────────────────────────────────────────────────────────
SUPPORTED_LANGUAGES = ["en", "hi", "mr", "ta"]  # English, Hindi, Marathi, Tamil
DEFAULT_LANGUAGE = "en"

LANGUAGE_NAMES = {
    "en": "English",
    "hi": "हिन्दी",
    "mr": "मराठी",
    "ta": "தமிழ்",
}

# ─── TTS ──────────────────────────────────────────────────────────────────────
TTS_BACKEND = os.getenv("TTS_BACKEND", "gtts")  # "gtts" or "pyttsx3"

# ─── Server ───────────────────────────────────────────────────────────────────
SERVER_HOST = "0.0.0.0"
SERVER_PORT = 8000
ALLOWED_ORIGINS = ["*"]  # Open for hackathon demo

# ─── Data Files ───────────────────────────────────────────────────────────────
SCHEMES_SEED_FILE = str(DATA_DIR / "schemes_seed.json")
FACILITIES_MH_FILE = str(DATA_DIR / "facilities_mh.json")
FACILITIES_TN_FILE = str(DATA_DIR / "facilities_tn.json")
RISK_RULES_FILE = str(DATA_DIR / "risk_rules.json")
SYNTHETIC_TRAINING_FILE = str(DATA_DIR / "synthetic_training.csv")

# ─── ABDM Mock Settings ───────────────────────────────────────────────────────
ABHA_ID_PREFIX = "ABHA"
MOCK_FHIR_PROFILE = "https://nrces.in/ndhm/fhir/r4/StructureDefinition/Patient"

# ─── App Metadata ─────────────────────────────────────────────────────────────
APP_NAME = "Swasthya Saathi AI Backend"
APP_VERSION = "1.0.0"
APP_DESCRIPTION = "PS9 Clinical Decision Support + PS11 Voice Health Navigator"
