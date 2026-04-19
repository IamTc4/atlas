"""
routers/darkweb.py — PS2: Patient PHI Leak Monitor
Simulates dark web intelligence scanning for health credential exposure.
Uses a local mock breach database — no external TOR/Onion deps needed.
"""
import re, random, hashlib, time
from datetime import datetime
from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()

# ---------- Pydantic Models ----------
class LeakScanRequest(BaseModel):
    abdm_id: Optional[str] = None
    email: Optional[str] = None
    phone: Optional[str] = None
    organisation: Optional[str] = None   # e.g. "District Hospital Pune"

class LeakFinding(BaseModel):
    finding_id: str
    severity: str          # CRITICAL | HIGH | MEDIUM
    data_type: str
    source_name: str
    source_type: str       # paste_site | forum | marketplace | leak_repo
    credibility: float
    freshness_days: int
    excerpt: str
    recommendation: str

# ---------- Mock Breach Intelligence DB ----------
MOCK_BREACH_SOURCES = [
    ("HealthLeaks[.]onion", "leak_repo", 0.92, 3),
    ("RaidForums Archive (2024)", "forum", 0.78, 180),
    ("PasteHound[.]cc", "paste_site", 0.65, 12),
    ("ABDM Shadow Marketplace", "marketplace", 0.88, 7),
    ("DataBreach[.]net Mirror", "leak_repo", 0.71, 45),
]

def gen_hash(seed: str) -> str:
    return hashlib.md5(seed.encode()).hexdigest()[:8].upper()

def scan_entity(value: str, data_type: str) -> List[dict]:
    """Deterministically generate findings based on input hash for demo reproducibility."""
    findings = []
    seed = int(gen_hash(value), 16)
    random.seed(seed)
    
    # Simulate 0-3 hits per entity
    n_hits = random.randint(0, 3)
    for i in range(n_hits):
        source = random.choice(MOCK_BREACH_SOURCES)
        severity = random.choice(["CRITICAL", "HIGH", "MEDIUM"])
        findings.append({
            "finding_id": f"PHI-{gen_hash(value+str(i))}",
            "severity": severity,
            "data_type": data_type,
            "source_name": source[0],
            "source_type": source[1],
            "credibility": source[2] - random.uniform(0, 0.1),
            "freshness_days": source[3],
            "excerpt": f"…[REDACTED]…{value[-4:] if len(value)>4 else '***'}…found in bulk dump of {random.randint(500,50000):,} records…",
            "recommendation": "Revoke and reissue ABDM credentials immediately. Notify CERT-In." if severity == "CRITICAL" else "Monitor for misuse. Recommend password reset.",
            "matched_value": f"***{value[-4:]}",
        })
    random.seed()  # Reset seed
    return findings

# ---------- Endpoints ----------
@router.post("/scan")
async def scan_for_leaks(req: LeakScanRequest):
    """PS2: Scan for leaked patient PHI or organizational credentials on dark web sources."""
    all_findings = []
    
    if req.abdm_id:
        all_findings += scan_entity(req.abdm_id, "Ayushman Bharat Digital Health ID")
    if req.email:
        all_findings += scan_entity(req.email, "Health Portal Email Credential")
    if req.phone:
        all_findings += scan_entity(req.phone, "Registered Mobile Number (OTP Intercept Risk)")
    if req.organisation:
        all_findings += scan_entity(req.organisation, "Organisational Credential / API Key")

    if not all_findings:
        return {
            "status": "clean",
            "total_findings": 0,
            "message": "No matches found in monitored dark web sources. Continue monitoring.",
            "sources_scanned": len(MOCK_BREACH_SOURCES),
            "findings": [],
        }
    
    critical = [f for f in all_findings if f["severity"] == "CRITICAL"]
    return {
        "status": "COMPROMISED" if critical else "AT_RISK",
        "total_findings": len(all_findings),
        "critical_count": len(critical),
        "sources_scanned": len(MOCK_BREACH_SOURCES),
        "findings": sorted(all_findings, key=lambda x: {"CRITICAL":0,"HIGH":1,"MEDIUM":2}[x["severity"]]),
        "immediate_action_required": len(critical) > 0,
    }

@router.get("/simulate")
async def simulate_breach_scan():
    """Demo scan with a known 'compromised' test identity."""
    req = LeakScanRequest(
        abdm_id="ABDM-14-2298-0041-9987",
        email="anm.worker@phc-pune.gov.in",
        organisation="District Hospital Aurangabad"
    )
    return await scan_for_leaks(req)
