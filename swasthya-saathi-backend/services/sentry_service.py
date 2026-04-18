"""
services/sentry_service.py — Sentry Error Tracking Integration
Free tier: 5000 errors/month + performance monitoring.
Captures every unhandled exception with full context.
"""

import os
import logging

logger = logging.getLogger("sentry_service")

_sentry_initialized = False


def init_sentry():
    """Initialize Sentry. Call once at app startup."""
    global _sentry_initialized
    if _sentry_initialized:
        return

    dsn = os.getenv("SENTRY_DSN", "")
    if not dsn or dsn.startswith("https://YOUR_KEY"):
        logger.warning("Sentry DSN not configured — error tracking disabled. Set SENTRY_DSN in .env")
        return

    try:
        import sentry_sdk
        from sentry_sdk.integrations.fastapi import FastApiIntegration
        from sentry_sdk.integrations.sqlalchemy import SqlalchemyIntegration
        from sentry_sdk.integrations.logging import LoggingIntegration

        sentry_logging = LoggingIntegration(
            level=logging.INFO,        # Capture INFO+ as breadcrumbs
            event_level=logging.ERROR, # Send ERROR+ as Sentry events
        )

        sentry_sdk.init(
            dsn=dsn,
            environment=os.getenv("SENTRY_ENVIRONMENT", "production"),
            traces_sample_rate=float(os.getenv("SENTRY_TRACES_SAMPLE_RATE", "0.2")),
            profiles_sample_rate=0.1,
            integrations=[
                FastApiIntegration(transaction_style="endpoint"),
                SqlalchemyIntegration(),
                sentry_logging,
            ],
            # Don't send sensitive fields
            before_send=_scrub_sensitive,
            # Release tag (shows in Sentry dashboard)
            release="swasthya-saathi@1.0.0",
        )
        _sentry_initialized = True
        logger.info("✅ Sentry error tracking initialized")

    except ImportError:
        logger.warning("sentry-sdk not installed. Run: pip install sentry-sdk[fastapi]")
    except Exception as e:
        logger.error(f"Sentry init failed: {e}")


def _scrub_sensitive(event, hint):
    """Remove passwords, tokens, and Aadhaar numbers before sending to Sentry."""
    SENSITIVE_KEYS = {"password", "password_hash", "token", "auth_token",
                      "aadhaar", "secret", "jwt_secret", "twilio_auth_token"}

    def scrub_dict(d):
        if not isinstance(d, dict):
            return d
        return {
            k: "[REDACTED]" if k.lower() in SENSITIVE_KEYS else scrub_dict(v)
            for k, v in d.items()
        }

    if "request" in event and "data" in event.get("request", {}):
        event["request"]["data"] = scrub_dict(event["request"]["data"])

    return event


def capture_exception(error: Exception, context: dict = None):
    """Manually capture an exception with optional context."""
    try:
        import sentry_sdk
        if context:
            with sentry_sdk.push_scope() as scope:
                for k, v in context.items():
                    scope.set_extra(k, v)
                sentry_sdk.capture_exception(error)
        else:
            sentry_sdk.capture_exception(error)
    except Exception:
        pass  # Never let Sentry crash the app


def set_user_context(user_id: str, role: str, district: str = None):
    """Tag Sentry events with user info (no PII)."""
    try:
        import sentry_sdk
        sentry_sdk.set_user({"id": user_id, "role": role, "district": district})
    except Exception:
        pass


def capture_message(msg: str, level: str = "info"):
    """Send a custom message to Sentry."""
    try:
        import sentry_sdk
        sentry_sdk.capture_message(msg, level=level)
    except Exception:
        pass
