"""
services/abdm_service.py — ABDM NHA Sandbox Integration
Connects to the real ABDM Facility Registry + ABHA ID APIs.
Falls back to local SQLite data when sandbox is unreachable.

Sandbox signup: https://sandbox.abdm.gov.in/applications/Home/signup
API docs:       https://sandbox.abdm.gov.in/swagger/
"""

import os
import logging
import httpx
from typing import Optional, List
from datetime import datetime, timezone

logger = logging.getLogger("abdm_service")

ABDM_BASE_URL      = os.getenv("ABDM_BASE_URL", "https://dev.abdm.gov.in")
ABDM_CLIENT_ID     = os.getenv("ABDM_CLIENT_ID", "")
ABDM_CLIENT_SECRET = os.getenv("ABDM_CLIENT_SECRET", "")
FACILITY_REG_URL   = os.getenv("ABDM_FACILITY_REGISTRY_URL", "https://facilitysbx.ndhm.gov.in")

_access_token: Optional[str] = None
_token_expires: Optional[datetime] = None


async def get_abdm_token() -> Optional[str]:
    """Get ABDM OAuth2 access token. Cached until expiry."""
    global _access_token, _token_expires

    if not ABDM_CLIENT_ID or ABDM_CLIENT_ID.startswith("your_"):
        logger.debug("ABDM credentials not configured — using local data")
        return None

    # Return cached token if still valid
    if _access_token and _token_expires and datetime.now(timezone.utc) < _token_expires:
        return _access_token

    try:
        async with httpx.AsyncClient(timeout=10) as client:
            resp = await client.post(
                f"{ABDM_BASE_URL}/gateway/v0.5/sessions",
                json={"clientId": ABDM_CLIENT_ID, "clientSecret": ABDM_CLIENT_SECRET},
                headers={"Content-Type": "application/json"},
            )
            resp.raise_for_status()
            data = resp.json()
            _access_token = data["accessToken"]
            # ABDM tokens expire in 5 minutes; cache for 4 min
            from datetime import timedelta
            _token_expires = datetime.now(timezone.utc) + timedelta(minutes=4)
            logger.info("✅ ABDM token refreshed")
            return _access_token
    except Exception as e:
        logger.warning(f"ABDM auth failed: {e} — falling back to local data")
        return None


async def search_facilities_abdm(
    district: str,
    state: str,
    facility_type: Optional[str] = None,
) -> List[dict]:
    """
    Search ABDM Facility Registry by district.
    Falls back to local SQLite data if ABDM unreachable.
    """
    token = await get_abdm_token()
    if not token:
        return []  # Caller should use local DB

    try:
        params = {
            "district": district,
            "state": state,
            "limit": 20,
        }
        if facility_type:
            params["facilityType"] = facility_type

        async with httpx.AsyncClient(timeout=15) as client:
            resp = await client.get(
                f"{FACILITY_REG_URL}/v1.0/facility/search",
                params=params,
                headers={
                    "Authorization": f"Bearer {token}",
                    "X-CM-ID": "sbx",
                },
            )
            resp.raise_for_status()
            data = resp.json()
            return _normalize_abdm_facilities(data.get("facilities", []))
    except Exception as e:
        logger.warning(f"ABDM facility search failed: {e}")
        return []


def _normalize_abdm_facilities(abdm_list: list) -> list:
    """Convert ABDM API response to our internal facility format."""
    result = []
    for f in abdm_list:
        result.append({
            "id":            f.get("facilityId", ""),
            "name":          f.get("facilityName", "Unknown"),
            "facility_type": f.get("facilityType", "PHC"),
            "district":      f.get("district", ""),
            "state":         f.get("state", ""),
            "latitude":      f.get("geoLocation", {}).get("latitude"),
            "longitude":     f.get("geoLocation", {}).get("longitude"),
            "phone":         f.get("contactDetails", {}).get("mobile"),
            "address":       f.get("address", {}).get("line1", ""),
            "services":      f.get("servicesList", []),
            "abdm_id":       f.get("facilityId"),  # HFR facility ID
            "source":        "abdm_live",
        })
    return result


async def verify_abha_id(abha_address: str) -> Optional[dict]:
    """
    Verify an ABHA (Ayushman Bharat Health Account) ID.
    Returns basic profile if valid, None if not found.
    """
    token = await get_abdm_token()
    if not token:
        return None

    try:
        async with httpx.AsyncClient(timeout=10) as client:
            resp = await client.get(
                f"{ABDM_BASE_URL}/v1/account/profile",
                headers={
                    "Authorization": f"Bearer {token}",
                    "X-Token": f"Bearer {token}",
                },
                params={"abhaAddress": abha_address},
            )
            if resp.status_code == 200:
                return resp.json()
            return None
    except Exception as e:
        logger.warning(f"ABHA verify failed: {e}")
        return None


def generate_mock_abha_id(name: str, phone: str) -> str:
    """
    Generate a mock ABHA-format ID for sandbox/offline use.
    Real ABHA IDs come from NHA after OTP verification.
    Format: 14-digit number (XX-XXXX-XXXX-XXXX)
    """
    import random
    digits = [str(random.randint(10, 99)) for _ in range(3)]
    abha_num = f"{digits[0]}-{digits[1][:4]}-{digits[2][:4]}-{random.randint(1000,9999)}"
    # ABHA health ID address format
    suffix = name.lower().replace(" ", "")[:6] + str(random.randint(10, 99))
    return f"{abha_num} | {suffix}@abdm"


# ── Facility Registry Status ──────────────────────────────────────────────────
async def get_hfr_status() -> dict:
    """Check ABDM Health Facility Registry connectivity."""
    token = await get_abdm_token()
    return {
        "abdm_configured": bool(ABDM_CLIENT_ID and not ABDM_CLIENT_ID.startswith("your_")),
        "abdm_connected":  token is not None,
        "sandbox_url":     ABDM_BASE_URL,
        "facility_url":    FACILITY_REG_URL,
        "note": "Apply at sandbox.abdm.gov.in for sandbox credentials" if not ABDM_CLIENT_ID else "",
    }
