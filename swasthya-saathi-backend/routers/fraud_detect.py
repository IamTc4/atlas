"""
routers/fraud_detect.py — PS4: Government Scheme Fraud Detector
Models common UPI/scheme fraud patterns as attack flows and warns citizens.
Integrated directly into the chatbot pipeline — no user reading required.
"""
import re, time, random
from datetime import datetime
from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()

# ---------- Pydantic Models ----------
class FraudCheckRequest(BaseModel):
    message: str          # Citizen's natural language report
    language: str = "en"

# ---------- Fraud Pattern Attack Flows ----------
# Each pattern is a tuple: (regex, fraud_type, severity, warning_text, safe_fact)
FRAUD_PATTERNS = [
    (
        r"(pay|payment|fee|charge|cost|rupees?|rs\.?|₹)\s*\d+.*(scheme|yojana|benefit|pmjay|pm-?jay|ayushman)",
        "Fee-for-Free-Scheme Scam",
        "CRITICAL",
        "🚨 WARNING: This is a known FRAUD PATTERN. Government health schemes like PM-JAY, PMSMA, and Janani Suraksha Yojana are 100% FREE. No legitimate official will ever ask you to pay to unlock a scheme benefit.",
        "The real PM-JAY scheme provides ₹5 Lakh coverage absolutely free. If anyone asks for payment, call the helpline: 14555."
    ),
    (
        r"(upi|google pay|gpay|phonepe|paytm).*(scheme|hospital|government|benefit|card|aadhaar|abdm)",
        "UPI Scheme Payment Scam",
        "CRITICAL",
        "🚨 FRAUD ALERT: Government hospitals and health schemes NEVER collect payments via UPI apps. This is a confirmed scam pattern where fraudsters impersonate health officials.",
        "Real government payments, if any, only happen through official portals (pmjay.gov.in). Report this fraud to cybercrime.gov.in."
    ),
    (
        r"(otp|one.?time.?password).*(aadhaar|health|abdm|hospital|scheme|government)",
        "OTP Phishing for Health ID",
        "CRITICAL",
        "🚨 DANGER: Never share your Aadhaar OTP with anyone over phone or messaging. This is OTP Phishing — a scammer is attempting to steal your ABDM Health ID or Aadhaar.",
        "Neither UIDAI, NHA, nor any government hospital will ever ask for your OTP over phone."
    ),
    (
        r"(fake|clone|download).*(app|application).*(health|swasthya|aarogya|pm-?jay|ayushman)",
        "Trojanised Health App Distribution",
        "HIGH",
        "⚠️ CAUTION: Be careful downloading health apps. Fraudsters create fake clones of official apps (like Aarogya Setu or ABDM) that steal your data.",
        "Only download apps from the official Google Play Store or from official government .gov.in websites."
    ),
    (
        r"(asha|anm|doctor).*(asking|wants?|requesting|collect|take).*(money|cash|fee|payment)",
        "Frontline Health Worker Corruption Report",
        "HIGH",
        "⚠️ WARNING: Frontline health workers (ASHAs, ANMs) are NOT permitted to collect fees for government scheme services. This is illegal.",
        "Report to the Chief Medical Officer (CMO) of your district or call 104 (Health Helpline)."
    ),
]

def analyze_message(msg: str, lang: str) -> dict:
    msg_lower = msg.lower()
    matched = []
    
    for pattern, fraud_type, severity, warning, safe_fact in FRAUD_PATTERNS:
        if re.search(pattern, msg_lower, re.IGNORECASE):
            matched.append({
                "fraud_type": fraud_type,
                "severity": severity,
                "warning": warning,
                "safe_fact": safe_fact,
                "detected_at": datetime.utcnow().isoformat() + "Z",
            })
    
    if matched:
        return {
            "fraud_detected": True,
            "total_patterns_matched": len(matched),
            "highest_severity": "CRITICAL" if any(m["severity"] == "CRITICAL" for m in matched) else "HIGH",
            "patterns": matched,
            "action": "Do NOT comply with this request. Call the National Helpline: 14555",
            "report_url": "https://cybercrime.gov.in",
        }
    return {
        "fraud_detected": False,
        "message": "No fraud patterns detected in this message. Stay vigilant.",
        "patterns": [],
    }

# ---------- Endpoints ----------
@router.post("/check")
async def fraud_check(req: FraudCheckRequest):
    """PS4: Analyze a citizen's message for UPI/scheme fraud patterns."""
    return analyze_message(req.message, req.language)

@router.get("/patterns")
async def list_patterns():
    """List all currently mapped fraud attack flow patterns."""
    return {
        "total_patterns": len(FRAUD_PATTERNS),
        "patterns": [
            {"name": p[1], "severity": p[2], "description": p[4]}
            for p in FRAUD_PATTERNS
        ]
    }

@router.get("/simulate")
async def simulate_fraud():
    """Inject a known fraud scenario for demo."""
    req = FraudCheckRequest(
        message="The ASHA worker is saying I need to pay ₹500 via Google Pay to activate my PM-JAY benefit card.",
        language="en"
    )
    return await fraud_check(req)
