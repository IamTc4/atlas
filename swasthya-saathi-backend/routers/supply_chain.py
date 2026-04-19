"""
routers/supply_chain.py — PS5: Medical Device & Software Supply Chain Risk Scorer
Accepts a dependency manifest or device metadata and scores supply chain risk.
Covers: CVE simulation, maintainer activity, typosquatting risk, dependency depth.
"""
import re, random, hashlib, json
from datetime import datetime
from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional, Dict, Any

router = APIRouter()

# ---------- Pydantic Models ----------
class Dependency(BaseModel):
    name: str
    version: Optional[str] = None
    ecosystem: str = "pip"  # pip | npm | maven | go

class SupplyChainScanRequest(BaseModel):
    dependencies: Optional[List[Dependency]] = None
    manifest_text: Optional[str] = None  # raw requirements.txt / package.json text
    ecosystem: str = "pip"

# ---------- Risk Scoring Engine ----------
# Known high-risk packages in the health/cloud space
HIGH_RISK_PACKAGES = {
    "log4j": ("CVE-2021-44228", 10.0, "Remote Code Execution — Log4Shell (CRITICAL)"),
    "requests": ("CVE-2023-32681", 6.1, "Proxy header injection in health API calls"),
    "pycrypto": ("CVE-2013-7459", 8.1, "Broken encryption — use pycryptodome instead"),
    "django": ("CVE-2024-24680", 7.5, "Denial of Service via large multiplier in Integerfield"),
    "pillow": ("CVE-2023-44271", 7.5, "Uncontrolled resource consumption in ImageFont"),
    "paramiko": ("CVE-2023-48795", 5.9, "Terrapin SSH prefix truncation attack"),
    "cryptography": ("CVE-2023-49083", 4.0, "NULL pointer dereference in PKCS12 parsing"),
}

TYPOSQUATTING_LOOKUPS = {
    "requets": "requests", "flast": "flask", "djnago": "django",
    "numppy": "numpy", "panads": "pandas", "sciikt": "scikit-learn",
    "fasapi": "fastapi", "pillow2": "pillow", "py-crypto": "pycryptodome",
}

def score_dependency(name: str, version: str, ecosystem: str) -> dict:
    name_lower = name.lower()
    seed = int(hashlib.md5(name.encode()).hexdigest()[:4], 16)
    random.seed(seed)
    
    risk_score = random.uniform(1.0, 4.0)  # baseline low risk
    issues = []
    
    # Check known CVEs
    for pkg, (cve_id, cvss, desc) in HIGH_RISK_PACKAGES.items():
        if pkg in name_lower:
            risk_score = max(risk_score, cvss)
            issues.append({"type": "CVE", "id": cve_id, "cvss": cvss, "description": desc})
    
    # Typosquatting check
    for typo, legit in TYPOSQUATTING_LOOKUPS.items():
        if name_lower == typo:
            risk_score = max(risk_score, 9.0)
            issues.append({"type": "TYPOSQUATTING", "id": "TSQ-001",
                           "description": f"Package '{name}' is a likely typosquat of '{legit}'. May be malicious."})
    
    # Maintainer / project health simulation
    last_commit_days = random.randint(10, 900)
    if last_commit_days > 365:
        risk_score += 1.5
        issues.append({"type": "ABANDONED", "id": "MNT-001",
                       "description": f"Package has not been updated in {last_commit_days} days. Maintenance risk."})
    
    # Dependency depth simulation
    dep_depth = random.randint(1, 12)
    if dep_depth > 8:
        risk_score += 0.8
        issues.append({"type": "DEEP_TREE", "id": "DEP-001",
                       "description": f"Transitive dependency depth: {dep_depth}. Increases attack surface significantly."})
    
    risk_score = round(min(risk_score, 10.0), 1)
    severity = "CRITICAL" if risk_score >= 9 else "HIGH" if risk_score >= 7 else "MEDIUM" if risk_score >= 4 else "LOW"
    
    random.seed()
    return {
        "name": name,
        "version": version or "unknown",
        "ecosystem": ecosystem,
        "risk_score": risk_score,
        "severity": severity,
        "issues": issues,
        "last_commit_days": last_commit_days,
        "transitive_depth": dep_depth,
        "recommendation": "Replace immediately." if severity == "CRITICAL" else "Monitor and plan upgrade." if severity in ("HIGH","MEDIUM") else "No action needed.",
    }

def parse_manifest(text: str, ecosystem: str) -> List[Dependency]:
    deps = []
    for line in text.strip().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        # requirements.txt: name==version or name>=version
        m = re.match(r"([a-zA-Z0-9_\-\.]+)[\s><=!~]{0,3}([0-9\.]*)", line)
        if m:
            deps.append(Dependency(name=m.group(1), version=m.group(2) or None, ecosystem=ecosystem))
    return deps

# ---------- Endpoints ----------
@router.post("/score")
async def score_supply_chain(req: SupplyChainScanRequest):
    """PS5: Score medical device/software dependencies for supply chain risk."""
    deps = req.dependencies or []
    if req.manifest_text:
        deps += parse_manifest(req.manifest_text, req.ecosystem)
    
    if not deps:
        return {"error": "Provide either 'dependencies' list or 'manifest_text'."}
    
    results = [score_dependency(d.name, d.version, d.ecosystem) for d in deps]
    critical = [r for r in results if r["severity"] == "CRITICAL"]
    
    return {
        "total_packages": len(results),
        "critical": len(critical),
        "high": len([r for r in results if r["severity"] == "HIGH"]),
        "overall_risk": "CRITICAL" if critical else "HIGH" if any(r["severity"]=="HIGH" for r in results) else "LOW",
        "packages": sorted(results, key=lambda x: -x["risk_score"]),
        "scanned_at": datetime.utcnow().isoformat() + "Z",
    }

@router.get("/simulate")
async def simulate_scan():
    """Demo scan with a sample medical device software manifest."""
    req = SupplyChainScanRequest(
        manifest_text="""
# Medical Device Scanner OS — requirements.txt
requests==2.24.0
pycrypto==2.6.1
django==4.2.1
log4j==2.14.0
pillow>=9.0
fastapi==0.95.0
paramiko==3.3.0
numppy==1.24.0  # typosquat test
""",
        ecosystem="pip"
    )
    return await score_supply_chain(req)
