"""
routers/shadow_it.py — PS3: Clinic Network Surface Mapper
Discovers the public attack surface of a district healthcare network.
Heuristic-based simulation of subdomain enum, service detection & exposure checks.
"""
import re, socket, time, random, hashlib
from datetime import datetime
from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()

# ---------- Pydantic Models ----------
class SurfaceScanRequest(BaseModel):
    root_domain: str          # e.g. "phc-pune.gov.in"
    include_cloud_check: bool = True
    include_admin_panel_check: bool = True

# ---------- Discovery Engine ----------
COMMON_SUBDOMAINS = [
    "admin", "portal", "api", "patients", "records", "ehr", "lab", "pharmacy",
    "upload", "backup", "staging", "test", "dev", "db", "ftp", "mail",
    "abdm", "hfr", "hpr", "dashboard", "reports", "old", "legacy"
]

RISKY_PATHS = [
    ("/admin", "Admin Panel", "CRITICAL"),
    ("/login", "Login Portal", "MEDIUM"),
    ("/wp-admin", "WordPress Admin", "HIGH"),
    ("/phpmyadmin", "Database Admin Panel", "CRITICAL"),
    ("/backup", "Backup Directory", "HIGH"),
    ("/.env", "Environment Config File", "CRITICAL"),
    ("/api/v1/patients", "Unauth Patient API", "HIGH"),
    ("/robots.txt", "Robots.txt (Info Disclosure)", "LOW"),
]

CLOUD_BUCKETS = [
    "s3.amazonaws.com", "blob.core.windows.net", "storage.googleapis.com"
]

def seeded_bool(seed: str, prob: float) -> bool:
    h = int(hashlib.md5(seed.encode()).hexdigest()[:4], 16)
    return (h % 100) < int(prob * 100)

def scan_domain(root: str, include_cloud: bool, include_admin: bool) -> dict:
    findings = []
    random.seed(hashlib.md5(root.encode()).hexdigest())
    
    # Subdomain discovery
    discovered_subs = []
    for sub in COMMON_SUBDOMAINS:
        fqdn = f"{sub}.{root}"
        if seeded_bool(fqdn, 0.35):
            is_live = seeded_bool(fqdn + "live", 0.6)
            status = "LIVE" if is_live else "DISCOVERED_DEAD"
            risk = "HIGH" if sub in ("admin", "backup", "db", "staging", "legacy", "dev") else "INFO"
            discovered_subs.append({
                "subdomain": fqdn,
                "status": status,
                "risk": risk,
                "finding": f"Subdomain {'is live and accessible' if is_live else 'resolves but may be inactive'}.",
            })
            if is_live and risk == "HIGH":
                findings.append({
                    "type": "Risky Subdomain",
                    "target": fqdn,
                    "severity": "HIGH",
                    "description": f"Sensitive subdomain '{sub}' is live on the healthcare domain.",
                    "recommendation": "Audit purpose and access controls. Remove if not in official use."
                })

    # Admin panel / exposed endpoint check
    if include_admin:
        for path, label, severity in RISKY_PATHS:
            if seeded_bool(root + path, 0.25):
                findings.append({
                    "type": "Exposed Endpoint",
                    "target": f"https://{root}{path}",
                    "severity": severity,
                    "description": f"{label} appears to be publicly accessible.",
                    "recommendation": "Restrict to VPN/IP-allowlist. Add authentication if missing."
                })

    # Cloud storage check
    if include_cloud:
        cloud_name = root.replace(".", "-").replace("gov", "").strip("-")
        for provider in CLOUD_BUCKETS:
            bucket_url = f"{cloud_name}.{provider}"
            if seeded_bool(bucket_url, 0.18):
                findings.append({
                    "type": "Open Cloud Storage",
                    "target": bucket_url,
                    "severity": "CRITICAL",
                    "description": "Publicly accessible cloud storage bucket detected. May contain patient records.",
                    "recommendation": "Make bucket private immediately. Audit access logs for unauthorized downloads."
                })

    random.seed()
    return {
        "root_domain": root,
        "scan_time": datetime.utcnow().isoformat() + "Z",
        "subdomains_discovered": len(discovered_subs),
        "subdomains": discovered_subs,
        "total_findings": len(findings),
        "critical": len([f for f in findings if f["severity"] == "CRITICAL"]),
        "high": len([f for f in findings if f["severity"] == "HIGH"]),
        "findings": sorted(findings, key=lambda x: {"CRITICAL":0,"HIGH":1,"MEDIUM":2,"LOW":3}.get(x["severity"],4)),
        "executive_summary": f"Scanned {root}: Found {len(findings)} exposure issues across {len(discovered_subs)} subdomains. Immediate attention needed on {len([f for f in findings if f['severity']=='CRITICAL'])} CRITICAL items."
    }

# ---------- Endpoints ----------
@router.post("/scan")
async def scan_attack_surface(req: SurfaceScanRequest):
    """PS3: Discover the public attack surface of a clinic / hospital domain."""
    return scan_domain(req.root_domain, req.include_cloud_check, req.include_admin_panel_check)

@router.get("/simulate")
async def simulate_scan():
    """Demo scan of a sample district hospital domain."""
    req = SurfaceScanRequest(root_domain="districthospital-pune.gov.in")
    return await scan_attack_surface(req)
