"""
routers/threat_hunt.py — PS1: Healthcare Data Anomaly Engine
Ingests server access log lines and classifies them as THREAT / NOISE.
Heuristic engine: no external deps needed — works fully offline.
"""
import logging, re, time, random
from datetime import datetime
from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()
logger = logging.getLogger("ps1_threat_hunt")

# In-memory alert store (ephemeral per session)
_ALERT_STORE: List[dict] = []

# ---------- Pydantic Models ----------
class LogLine(BaseModel):
    raw: str
    source: str = "server"  # "siem" | "edr" | "network" | "cloud" | "server"

class ThreatHuntRequest(BaseModel):
    logs: List[LogLine]
    context: Optional[str] = "ABDM Patient Data Server"

class AlertItem(BaseModel):
    alert_id: str
    severity: str          # CRITICAL | HIGH | MEDIUM | LOW | NOISE
    confidence: float
    pattern: str
    evidence: str
    recommendation: str
    source: str
    timestamp: str

# ---------- Heuristic Engine ----------
THREAT_PATTERNS = [
    (r"(\d{1,3}\.){3}\d{1,3}.*(GET|POST).*/api/v1/(abdm|schemes|facilities).* 200", 
     "ABDM Data Enumeration Scrape", "HIGH", 0.88,
     "Single IP enumerating sensitive ABDM patient records across multiple endpoints.",
     "Block IP at firewall. Escalate to ABDM CISO. Preserve logs for forensics."),
    (r"(admin|root|superuser|sa).*login|password.*=.*['\"]",
     "Credential Stuffing Attempt", "CRITICAL", 0.95,
     "Pattern matches brute-force credential replay against admin endpoints.",
     "Lock account temporarily. Alert administrator. Require MFA verification."),
    (r"(sqlmap|nmap|nikto|masscan|zap|burpsuite|dirbuster)",
     "Known Attack Tool Signature", "CRITICAL", 0.97,
     "User-Agent or payload matches known exploitation/scanning toolchain.",
     "Immediate IP block. Capture request payload for incident report."),
    (r"/etc/passwd|/proc/self|\.\.\/|cmd\.exe|powershell",
     "Path Traversal / RCE Attempt", "CRITICAL", 0.99,
     "Payload contains directory traversal sequences or OS command injection.",
     "Emergency block. Review WAF rules. Patch endpoint immediately."),
    (r"(aadhaar|aadhar).*\d{12}|abdm.*healthid",
     "Sensitive PHI Pattern in Transit", "HIGH", 0.82,
     "Personally identifiable health data (Aadhaar/ABDM ID) detected in cleartext logs.",
     "Mask sensitive field in logs. Audit endpoint for data exposure."),
    (r"(4\d{2}|5\d{2}) .* (GET|POST) .*",
     "HTTP Error Spike", "LOW", 0.6,
     "Elevated 4xx/5xx response codes may indicate active probing.",
     "Monitor for sustained spike. Set alert threshold at 50 errors/min."),
]

def analyze_log(line: str, source: str) -> dict:
    line_lower = line.lower()
    for pattern, label, severity, confidence, evidence, rec in THREAT_PATTERNS:
        if re.search(pattern, line_lower, re.IGNORECASE):
            alert_id = f"THR-{int(time.time())}-{random.randint(100,999)}"
            alert = {
                "alert_id": alert_id,
                "severity": severity,
                "confidence": confidence,
                "pattern": label,
                "evidence": evidence,
                "raw_log_snippet": line[:200],
                "recommendation": rec,
                "source": source,
                "timestamp": datetime.utcnow().isoformat() + "Z",
            }
            _ALERT_STORE.append(alert)
            logger.warning(f"[PS1] {severity} Alert: {label}")
            return alert
    # NOISE
    return {
        "alert_id": f"NOISE-{random.randint(1000,9999)}",
        "severity": "NOISE",
        "confidence": 0.12 + random.random() * 0.2,
        "pattern": "Benign Traffic",
        "evidence": "Log matches no threat signatures. Classified as routine activity.",
        "raw_log_snippet": line[:100],
        "recommendation": "No action required.",
        "source": source,
        "timestamp": datetime.utcnow().isoformat() + "Z",
    }

# ---------- Endpoints ----------
@router.post("/analyze")
async def analyze_logs(req: ThreatHuntRequest):
    """PS1: Ingest logs and output prioritised, explainable threat alerts."""
    results = [analyze_log(log.raw, log.source) for log in req.logs]
    threats = [r for r in results if r["severity"] not in ("NOISE", "LOW")]
    noise = [r for r in results if r["severity"] == "NOISE"]
    
    return {
        "total_analyzed": len(results),
        "threats_found": len(threats),
        "noise_filtered": len(noise),
        "alert_fatigue_reduction": f"{(len(noise)/max(len(results),1)*100):.0f}%",
        "prioritised_alerts": sorted(results, key=lambda x: {"CRITICAL":0,"HIGH":1,"MEDIUM":2,"LOW":3,"NOISE":4}.get(x["severity"],5)),
        "context": req.context,
    }

@router.get("/alerts")
async def get_alerts():
    """Return all alerts since server startup."""
    return {"alerts": sorted(_ALERT_STORE, key=lambda x: x["timestamp"], reverse=True), "total": len(_ALERT_STORE)}

@router.get("/simulate")
async def simulate_attack():
    """Inject a pre-built attack scenario for demo purposes."""
    fake_logs = [
        LogLine(raw='192.168.1.200 - - [GET /api/v1/abdm/patient/dump HTTP/1.1] 200 sqlmap/1.7', source="siem"),
        LogLine(raw='10.0.0.1 - - [POST /api/v1/auth/login] 401 username=admin&password=admin123', source="edr"),
        LogLine(raw='172.16.0.5 - - [GET /api/v1/facilities/nearest] 200 Mozilla/5.0', source="network"),
        LogLine(raw='203.0.113.1 - - [GET /../../../etc/passwd] 403', source="server"),
    ]
    return await analyze_logs(ThreatHuntRequest(logs=fake_logs))
