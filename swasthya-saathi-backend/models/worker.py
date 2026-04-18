"""models/worker.py — PS9 Worker Mode Pydantic Models"""
from pydantic import BaseModel, Field
from typing import Optional, List, Dict


class VitalsInput(BaseModel):
    # Patient identity (optional for quick assessment)
    patient_id: Optional[str] = None
    patient_name: Optional[str] = None
    age: Optional[int] = None

    # Maternal vitals
    bp_systolic: Optional[int] = None       # mmHg
    bp_diastolic: Optional[int] = None      # mmHg
    weeks_gestation: Optional[int] = None
    muac_cm: Optional[float] = None         # mid-upper arm circumference
    hb_gdl: Optional[float] = None          # haemoglobin g/dL
    fhr_bpm: Optional[int] = None           # foetal heart rate
    temperature_c: Optional[float] = None
    spo2_percent: Optional[float] = None
    pulse_bpm: Optional[int] = None

    # Symptoms / examination findings
    oedema: Optional[bool] = None           # pedal oedema
    headache: Optional[bool] = None
    visual_disturbance: Optional[bool] = None
    convulsions: Optional[bool] = None
    bleeding: Optional[bool] = None         # antepartum haemorrhage
    leaking_liquor: Optional[bool] = None   # PROM
    malpresentation: Optional[bool] = None
    reduced_fetal_movement: Optional[bool] = None
    pallor: Optional[bool] = None
    jaundice: Optional[bool] = None
    blood_glucose_mgdl: Optional[float] = None

    # Neonatal specific
    is_neonate: bool = False
    birth_weight_kg: Optional[float] = None
    neonate_breathing_issues: Optional[bool] = None
    neonate_jaundice: Optional[bool] = None
    neonate_not_feeding: Optional[bool] = None

    language: str = "en"
    worker_id: Optional[str] = None
    facility_id: Optional[str] = None


class ConditionDetected(BaseModel):
    condition: str
    confidence: float
    icd_code: Optional[str] = None
    evidence: List[str]


class ReferralRecommendation(BaseModel):
    action: str             # "REFER_IMMEDIATELY"|"REFER_TODAY"|"MONITOR"|"ROUTINE"
    destination: str        # "CHC"|"District Hospital"|"Sub-Centre"
    priority: str           # "CRITICAL"|"HIGH"|"MEDIUM"|"LOW"
    transport_urgency: str  # "within 30 min"|"within 2 hours"|"within 24 hours"


class CDSSResult(BaseModel):
    risk_level: str                         # "CRITICAL"|"HIGH"|"MEDIUM"|"LOW"
    risk_score: float                       # 0.0–1.0
    conditions_detected: List[ConditionDetected]
    referral_recommendation: ReferralRecommendation
    rationale: Dict[str, str]              # {"en": "...", "hi": "..."}
    safe_actions: List[str]
    worker_agency_note: str
    assessment_id: str
    timestamp: str


class ReferralSlipRequest(BaseModel):
    cdss_result: CDSSResult
    patient_id: Optional[str] = None
    patient_name: Optional[str] = None
    patient_age: Optional[int] = None
    vitals: Optional[VitalsInput] = None
    referring_facility: Optional[str] = None
    destination_facility: Optional[str] = None
    worker_name: Optional[str] = None
    language: str = "en"


class ReferralSlipResponse(BaseModel):
    pdf_base64: str
    referral_id: str
    language: str
