"""
main.py — Swasthya Saathi AI Backend (Production)
FastAPI entry point. Registers all routers, loads AI models at startup.
Run: uvicorn main:app --host 0.0.0.0 --port 8000 --workers 2
"""

import logging
import time
import os
import sys
from contextlib import asynccontextmanager
from pathlib import Path

# Add project root to sys.path to allow importing from 'ivr/' directory
sys.path.append(str(Path(__file__).parent.parent))

# Load .env file first (before any other imports that read os.getenv)
try:
    from dotenv import load_dotenv
    load_dotenv(Path(__file__).parent / ".env")
except ImportError:
    pass  # dotenv optional; env vars from shell also work

# ─── Httpx Dependency Patch (Resolves googletrans vs sentence_transformers conflict) ───
import httpx
if not hasattr(httpx, "TimeoutException"):
    httpx.TimeoutException = httpx.Timeout
if not hasattr(httpx, "NetworkError"):
    httpx.NetworkError = httpx.ConnectError

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles

from config import (
    APP_NAME, APP_VERSION, APP_DESCRIPTION,
    ALLOWED_ORIGINS, SERVER_HOST, SERVER_PORT,
    DATA_DIR,
)
from database import create_tables, seed_from_json

# ─── Logging ──────────────────────────────────────────────────────────────────
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
logger = logging.getLogger("swasthya_saathi")

# ─── Sentry (init before lifespan so startup errors are captured) ─────────────
from services.sentry_service import init_sentry
init_sentry()

# ─── Lifespan — Model Loading ─────────────────────────────────────────────────
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Load AI models, seed DB, and create auth tables at startup."""
    logger.info("🚀 Swasthya Saathi AI Server starting up...")
    t0 = time.time()

    # 1. Create DB tables + seed data (schemes + all-state facilities)
    create_tables()
    seed_from_json()

    # Seed all-state facilities if not yet seeded
    try:
        from database import SessionLocal, Facility
        import json
        allstates_file = str(DATA_DIR / "facilities_allstates.json")
        if os.path.exists(allstates_file):
            db = SessionLocal()
            count = db.query(Facility).count()
            db.close()
            if count < 20:  # Already have MH+TN (~15+10), add all states
                db = SessionLocal()
                with open(allstates_file, encoding="utf-8") as f:
                    facilities = json.load(f)
                existing_ids = {f.id for f in db.query(Facility).all()}
                added = 0
                for fac in facilities:
                    if fac["id"] not in existing_ids:
                        db.add(Facility(**fac))
                        added += 1
                db.commit()
                db.close()
                logger.info(f"✅ Seeded {added} all-state facilities")
    except Exception as e:
        logger.warning(f"All-state facility seed error: {e}")

    logger.info("✅ Database ready")

    # 2. Create auth Users table
    try:
        from auth import create_user_table
        create_user_table()
        logger.info("✅ Auth tables ready")
    except Exception as e:
        logger.warning(f"Auth table error: {e}")

    # 3. Load Whisper model
    try:
        from services.whisper_service import get_whisper_model
        get_whisper_model()
        logger.info("✅ Whisper ASR model loaded")
    except Exception as e:
        logger.warning(f"⚠️  Whisper model failed: {e}. STT will be unavailable.")

    # 4. Pre-index schemes into semantic vector store (RAG)
    try:
        from database import SessionLocal, Scheme as SchemeModel
        from services.semantic_scheme_service import semantic_scheme_service
        _db = SessionLocal()
        all_schemes = _db.query(SchemeModel).all()
        _db.close()
        scheme_dicts = [
            {
                "id": s.id, "name_en": s.name_en, "benefit_en": s.benefit_en,
                "eligibility_rules": s.eligibility_rules,
                "documents_required": s.documents_required,
                "website": s.website,
            }
            for s in all_schemes
        ]
        import asyncio
        await asyncio.get_running_loop().run_in_executor(None, semantic_scheme_service.index_schemes, scheme_dicts)
        logger.info("✅ Semantic scheme index ready")
    except Exception as e:
        logger.warning(f"⚠️ Semantic scheme indexing failed: {e}")

    # (PS9 CDSS removed)

    elapsed = time.time() - t0
    public_url = os.getenv("NGROK_URL", f"http://{SERVER_HOST}:{SERVER_PORT}")
    logger.info(f"🏥 Server ready in {elapsed:.1f}s")
    logger.info(f"📡 Public URL: {public_url}")
    logger.info(f"📚 API docs:   {public_url}/docs")
    yield

    logger.info("🛑 Swasthya Saathi AI Server shutting down...")


# ─── FastAPI App ──────────────────────────────────────────────────────────────
app = FastAPI(
    title=APP_NAME,
    version=APP_VERSION,
    description=APP_DESCRIPTION,
    docs_url="/docs",
    redoc_url="/redoc",
    lifespan=lifespan,
)

# Static Files (for WhatsApp Audio summaries)
static_path = os.path.join(os.path.dirname(__file__), "static")
if not os.path.exists(static_path):
    os.makedirs(static_path)
app.mount("/static", StaticFiles(directory=static_path), name="static")

# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=ALLOWED_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ─── Global Exception Handler (sends to Sentry) ───────────────────────────────
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    from services.sentry_service import capture_exception
    capture_exception(exc, context={"path": str(request.url), "method": request.method})
    logger.error(f"Unhandled error: {exc}", exc_info=True)
    return JSONResponse(status_code=500, content={
        "error": "Internal server error",
        "detail": str(exc) if os.getenv("DEBUG") else "Contact support",
    })

# ─── Register Routers ─────────────────────────────────────────────────────────
from routers import (
    speech, nlp, schemes, facilities, summary, abdm, language, escalate, 
    paramedic_ivr, dashboard, sms_webhook, voice_token, friend_flows, cdss, referral,
    threat_hunt, darkweb, shadow_it, fraud_detect, supply_chain, apk_detect, deepfake, federated,
    twilio_ivr
)
from auth import router as auth_router

# Infrastructure & Auth
app.include_router(auth_router,          prefix="/api/v1/auth",       tags=["Auth"])
app.include_router(twilio_ivr.router,    prefix="/api/v1/ivr",        tags=["Phone / Voice Calls (IVR)"])
app.include_router(dashboard.router,     prefix="/dashboard",         tags=["Admin Dashboard"])
app.include_router(voice_token.router,   prefix="/api/v1/voice",      tags=["Browser Calling"])

# Core Health Navigator
app.include_router(friend_flows.router,  prefix="/api/v1/friend",     tags=["AI Health Navigator"])
app.include_router(cdss.router,          prefix="/api/v1/cdss",       tags=["Clinical Decision Support"])
app.include_router(paramedic_ivr.router, prefix="/api/v1/emergency",  tags=["Emergency Dispatch"])
app.include_router(schemes.router,       prefix="/api/v1/schemes",    tags=["Scheme Eligibility"])
app.include_router(facilities.router,    prefix="/api/v1/facilities", tags=["Facility Registry"])
app.include_router(summary.router,       prefix="/api/v1/summary",    tags=["Entitlement Summary"])
app.include_router(referral.router,      prefix="/api/v1/referral",   tags=["Referral Slip"])
app.include_router(sms_webhook.router,   prefix="/api/v1/sms",        tags=["2G SMS Gateway"])

# Security Intelligence
app.include_router(threat_hunt.router,   prefix="/api/v1/sec/threats",tags=["Threat Intelligence"])
app.include_router(darkweb.router,       prefix="/api/v1/sec/darkweb",tags=["Credential Monitoring"])
app.include_router(shadow_it.router,     prefix="/api/v1/sec/shadow", tags=["Network Surface"])
app.include_router(fraud_detect.router,  prefix="/api/v1/sec/fraud",  tags=["Fraud Detection"])
app.include_router(supply_chain.router,  prefix="/api/v1/sec/supply", tags=["Supply Chain Risk"])
app.include_router(apk_detect.router,    prefix="/api/v1/sec/apk",    tags=["Mobile App Security"])
app.include_router(deepfake.router,      prefix="/api/v1/sec/kyc",    tags=["Identity Verification"])
app.include_router(federated.router,     prefix="/api/v1/sec/ncd",    tags=["Disease Surveillance"])

# Shared Utilities
app.include_router(abdm.router,          prefix="/api/v1/abdm",       tags=["ABDM Data"])
app.include_router(language.router,      prefix="/api/v1/language",   tags=["Translation"])
app.include_router(speech.router,        prefix="/api/v1/speech",     tags=["Speech Services"])
app.include_router(nlp.router,           prefix="/api/v1/nlp",        tags=["NLP Engine"])
app.include_router(escalate.router,      prefix="/api/v1/escalate",   tags=["Escalation Bridge"])

@app.get("/api/v1/scraper/run", tags=["External Modules"])
async def run_scraper():
    from services.scraper_service import scrape_and_update_db
    return scrape_and_update_db()


# ─── Health Check ─────────────────────────────────────────────────────────────
@app.get("/health", tags=["Health"])
async def health_check():
    """Comprehensive health check for monitoring and deployment validation."""
    from services.abdm_service import get_hfr_status
    abdm_status = await get_hfr_status()

    whisper_ok = False
    risk_model_ok = False
    sentry_ok = False
    auth_ok = False

    try:
        from services.whisper_service import _whisper_model
        whisper_ok = _whisper_model is not None
    except Exception:
        pass

    try:
        import sentry_sdk
        sentry_ok = bool(os.getenv("SENTRY_DSN"))
    except Exception:
        pass
    try:
        from auth import User
        from database import SessionLocal
        db = SessionLocal()
        db.query(User).count()
        db.close()
        auth_ok = True
    except Exception:
        pass

    return {
        "status": "ok",
        "version": APP_VERSION,
        "public_url": os.getenv("NGROK_URL", "not set"),
        "models": {
            "whisper_asr":      whisper_ok,

        },
        "services": {
            "sentry_tracking":  sentry_ok,
            "auth_jwt":         auth_ok,
            "sms_twilio":       bool(os.getenv("TWILIO_ACCOUNT_SID", "").startswith("AC")),
            "abdm_sandbox":     abdm_status.get("abdm_connected", False),
        },
        "supported_languages": ["en", "hi", "mr", "ta"],
        "facility_coverage":   "MH + TN + 18 more states",
        "abdm": abdm_status,
    }


@app.get("/", tags=["Health"])
async def root():
    import os
    from fastapi.responses import FileResponse
    portal_path = os.path.join(os.path.dirname(__file__), "static", "portal.html")
    if os.path.exists(portal_path):
        return FileResponse(portal_path)
    
    public = os.getenv("NGROK_URL", f"http://localhost:{SERVER_PORT}")
    return {
        "message": "Swasthya Saathi AI Backend",
        "docs":    f"{public}/docs",
        "health":  f"{public}/health",
    }
