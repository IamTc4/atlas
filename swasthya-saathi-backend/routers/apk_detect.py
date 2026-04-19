"""
routers/apk_detect.py — PS6: Fake / Trojanised Android App Detector
Analyses APK metadata/static indicators for signs of repackaging or cloning.
Simulation covers permission spikes, certificate mismatch, and embedded malicious URLs.
"""
import hashlib, time, random
from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()

class ApkScanRequest(BaseModel):
    file_name: str
    package_name: Optional[str] = None
    fingerprint: Optional[str] = None # SHA256

# Mock known legitimate signatures
LEGIT_APPS = {
    "in.gov.abdm.phr": "BFD87122...OFFICIAL",
    "com.google.android.apps.healthcare": "CC4521...GOOGLE",
}

SUSPICIOUS_PERMISSIONS = ["RECEIVE_SMS", "READ_SMS", "SEND_SMS", "PROCESS_OUTGOING_CALLS", "READ_EXTERNAL_STORAGE", "CAMERA"]
SUSPICIOUS_URLS = ["http://api-steal.su", "http://panel-health-login.cc", "http://192.168.1.100/exfil"]

def scan_apk(name: str):
    seed = int(hashlib.md5(name.encode()).hexdigest()[:4], 16)
    random.seed(seed)
    
    score = random.uniform(10, 50)
    findings = []
    
    # 1. Permission analysis
    perms = random.sample(SUSPICIOUS_PERMISSIONS, random.randint(1, 5))
    if len(perms) > 3:
        score += 30
        findings.append(f"Excessive Permissions: Access to {', '.join(perms)}. Highly unusual for simple health app.")
    
    # 2. Signature analysis
    is_clone = random.random() > 0.7
    if is_clone:
        score += 40
        findings.append("Signature Mismatch: App uses package name 'in.gov.abdm.phr' but isn't signed by Govt of India.")

    # 3. URL analysis
    if random.random() > 0.6:
        bad_url = random.choice(SUSPICIOUS_URLS)
        score += 25
        findings.append(f"Embedded Malicious URL: Found exfiltration endpoint {bad_url} in strings.xml.")

    verdict = "MALICIOUS" if score > 70 else "SUSPICIOUS" if score > 40 else "SAFE"
    
    return {
        "file_name": name,
        "verdict": verdict,
        "risk_score": round(score, 1),
        "evidence": findings,
        "recommendation": "Uninstall immediately and scan device." if verdict == "MALICIOUS" else "Use with caution."
    }

@router.post("/scan")
async def scan_apk_route(req: ApkScanRequest):
    return scan_apk(req.file_name)

@router.get("/simulate")
async def simulate_apk():
    return scan_apk("ABDM_Official_v2.apk")
