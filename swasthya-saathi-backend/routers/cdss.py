"""
routers/cdss.py — Clinical Decision Support System API endpoints
POST /api/v1/cdss/predict — XGBoost + SHAP risk prediction from vitals
POST /api/v1/cdss/analyse-voice — Acoustic stress detection from audio bytes
POST /api/v1/cdss/analyse-text — Text-proxy acoustic stress detection
POST /api/v1/cdss/assess — Flutter-compatible clinical assessment
"""

from fastapi import APIRouter, UploadFile, File
from pydantic import BaseModel, Field
from typing import Optional, List

router = APIRouter()


class VitalsRequest(BaseModel):
    patient_id:    Optional[str] = None
    age:           float = Field(25, ge=10, le=120)
    systolic_bp:   float = Field(120, ge=60, le=250)
    diastolic_bp:  float = Field(80, ge=40, le=150)
    blood_sugar:   float = Field(95, ge=40, le=500)
    hemoglobin:    float = Field(12, ge=3, le=20)
    spo2:          float = Field(98, ge=60, le=100)
    heart_rate:    float = Field(80, ge=30, le=200)
    bmi:           float = Field(22, ge=10, le=60)
    language:      str   = "en"


class FlutterAssessmentRequest(BaseModel):
    bp_systolic: Optional[float] = None
    bp_diastolic: Optional[float] = None
    muac_cm: Optional[float] = None
    hb_gdl: Optional[float] = None
    fhr_bpm: Optional[float] = None
    oedema: bool = False
    headache: bool = False
    bleeding: bool = False
    convulsions: bool = False
    reduced_foetal_movement: bool = False
    is_neonate: bool = False
    birth_weight_kg: Optional[float] = None
    hypothermia: bool = False
    poor_feeding: bool = False
    jaundice: bool = False
    patient_name: Optional[str] = None
    worker_id: Optional[str] = None
    language: str = "en"


class TextStressRequest(BaseModel):
    transcript: str
    language:   str = "en"
    session_id: Optional[str] = None


@router.post("/predict", summary="Clinical Risk Prediction (Explainable XGBoost)")
async def predict_risk(req: VitalsRequest):
    """
    Accepts patient vitals and returns an explainable risk assessment.
    Powered by XGBoost + SHAP-style attribution — explains exactly *why* the risk was flagged.
    """
    from services.cdss_service import cdss_service

    vitals = {
        "age":          req.age,
        "systolic_bp":  req.systolic_bp,
        "diastolic_bp": req.diastolic_bp,
        "blood_sugar":  req.blood_sugar,
        "hemoglobin":   req.hemoglobin,
        "spo2":         req.spo2,
        "heart_rate":   req.heart_rate,
        "bmi":          req.bmi,
    }
    result = cdss_service.predict(vitals)
    result["patient_id"] = req.patient_id
    return result


def _assess_flutter_vitals(req: FlutterAssessmentRequest) -> dict:
    """Self-contained rule-based CDSS engine for Flutter Worker Mode vitals."""
    conditions: List[str] = []
    rationale:  List[str] = []
    recs:       List[str] = []
    risk        = "LOW"
    confidence  = 0.82
    destination = "Sub-Centre / ASHA Follow-up"
    urgency     = "Routine visit"
    transport   = "Self / Village transport"

    if req.is_neonate:
        bw = req.birth_weight_kg or 2.8
        if bw < 1.5:
            conditions.append("Extreme Low Birth Weight (<1.5 kg)")
            rationale.append(f"Birth weight {bw:.1f} kg is critically low")
            recs.append("Immediate SNCU/NICU referral; Kangaroo Mother Care")
            risk = "CRITICAL"; confidence = 0.95
        elif bw < 2.5:
            conditions.append("Low Birth Weight (<2.5 kg)")
            rationale.append(f"Birth weight {bw:.1f} kg requires close monitoring")
            recs.append("Refer to SNCU; initiate Kangaroo Mother Care")
            risk = "HIGH"; confidence = 0.88
        if req.hypothermia:
            conditions.append("Neonatal Hypothermia")
            rationale.append("Hypothermia increases risk of metabolic acidosis")
            recs.append("Skin-to-skin contact; warm environment; refer if persists")
            risk = "HIGH" if risk == "LOW" else risk
        if req.poor_feeding:
            conditions.append("Poor Feeding / Weak Suck Reflex")
            rationale.append("Poor feeding can indicate sepsis or metabolic issue")
            recs.append("Assess for sepsis; consider IV fluids at CHC")
            risk = "HIGH" if risk in ["LOW", "MEDIUM"] else risk
        if req.jaundice:
            conditions.append("Neonatal Jaundice")
            rationale.append("Jaundice within 24h or severe requires phototherapy")
            recs.append("Assess serum bilirubin; refer for phototherapy if indicated")
            risk = "MEDIUM" if risk == "LOW" else risk
        if req.convulsions:
            conditions.append("Neonatal Seizures")
            rationale.append("Seizures indicate CNS involvement — emergency referral required")
            recs.append("IV Phenobarbitone at district hospital; emergency transfer now")
            risk = "CRITICAL"; confidence = 0.97
        destination = "SNCU / District Hospital" if risk in ["HIGH", "CRITICAL"] else "CHC"
        urgency     = "Immediate (within 30 min)" if risk == "CRITICAL" else "Within 2 hours" if risk == "HIGH" else "Within 24 hours"
        transport   = "108 Ambulance" if risk in ["HIGH", "CRITICAL"] else "Janani Express"
    else:
        sys_bp = req.bp_systolic or 120
        dia_bp = req.bp_diastolic or 80
        muac   = req.muac_cm   or 24.0
        hb     = req.hb_gdl    or 11.0
        fhr    = req.fhr_bpm   or 140

        if req.convulsions:
            conditions.append("Eclamptic Seizures")
            rationale.append("Active convulsions = obstetric emergency")
            recs.append("Load MgSO4 immediately; 108 Ambulance; left lateral position")
            risk = "CRITICAL"; confidence = 0.97
        if req.bleeding:
            conditions.append("Antepartum Haemorrhage (APH)")
            rationale.append("Vaginal bleeding in pregnancy is a serious obstetric emergency")
            recs.append("Do NOT do vaginal exam; IV access; immediate referral to District Hospital")
            risk = "CRITICAL"; confidence = 0.95
        if sys_bp >= 160 or dia_bp >= 110:
            conditions.append("Severe Pre-Eclampsia / Eclampsia Risk")
            rationale.append(f"BP {sys_bp}/{dia_bp} mmHg is severely elevated (≥160/110)")
            recs.append("Administer MgSO4; anti-hypertensive; immediate referral")
            if risk != "CRITICAL": risk = "CRITICAL"; confidence = 0.94
        elif sys_bp >= 140 or dia_bp >= 90:
            conditions.append("Pre-Eclampsia (Hypertension in Pregnancy)")
            rationale.append(f"BP {sys_bp}/{dia_bp} mmHg ≥ 140/90 threshold")
            recs.append("Refer to CHC for monitoring; restrict sodium; bedrest")
            if risk == "LOW": risk = "HIGH"; confidence = 0.89
        if muac < 21:
            conditions.append("Severe Acute Malnutrition (SAM)")
            rationale.append(f"MUAC {muac:.1f} cm < 21 cm threshold")
            recs.append("Therapeutic feeding (RUTF); NRC referral if complications")
            if risk == "LOW": risk = "HIGH"
        elif muac < 23:
            conditions.append("Moderate Acute Malnutrition (MAM)")
            rationale.append(f"MUAC {muac:.1f} cm (23 cm threshold)")
            recs.append("Supplementary feeding; iron-folate supplementation")
            if risk == "LOW": risk = "MEDIUM"
        if hb < 7.0:
            conditions.append("Severe Anaemia (Hb <7 g/dL)")
            rationale.append(f"Haemoglobin {hb:.1f} g/dL — transfusion risk")
            recs.append("Blood transfusion at District Hospital; IV iron-sucrose")
            if risk == "LOW": risk = "HIGH"
        elif hb < 10.0:
            conditions.append("Moderate Anaemia (Hb <10 g/dL)")
            rationale.append(f"Haemoglobin {hb:.1f} g/dL — double-dose iron needed")
            recs.append("Oral iron-folate (double dose); dietary counselling")
            if risk == "LOW": risk = "MEDIUM"
        if fhr < 110 or fhr > 160:
            conditions.append("Abnormal Foetal Heart Rate")
            rationale.append(f"FHR {fhr} bpm outside normal 110–160 bpm range")
            recs.append("Left lateral position; O2; refer for CTG monitoring")
            if risk in ["LOW", "MEDIUM"]: risk = "HIGH"
        if req.oedema and req.headache and sys_bp >= 130:
            conditions.append("Pre-Eclampsia Symptom Cluster")
            rationale.append("Oedema + headache + borderline BP = classic triad")
            recs.append("Refer to CHC/DH for BP monitoring and protein urine test")
            if risk in ["LOW", "MEDIUM"]: risk = "HIGH"
        if req.reduced_foetal_movement:
            conditions.append("Reduced Foetal Movement (RFM)")
            rationale.append("Reduced movements may indicate foetal distress")
            recs.append("Refer for biophysical profile / CTG at District Hospital")
            if risk == "LOW": risk = "HIGH"

        if risk == "CRITICAL":
            destination = "District Hospital / CEmONC"
            urgency     = "Immediate (within 30 min)"
            transport   = "108 Emergency Ambulance"
        elif risk == "HIGH":
            destination = "CHC / 24×7 PHC"
            urgency     = "Within 2 hours"
            transport   = "Janani Express / 108"
        elif risk == "MEDIUM":
            destination = "PHC"
            urgency     = "Within 24 hours"
            transport   = "Janani Express"

    if not conditions:
        conditions.append("No high-risk conditions identified")
        rationale.append("All vitals within acceptable range")
        recs.append("Continue routine ANC/PNC visits; take IFA tablets daily")

    return {
        "risk_level":            risk,
        "confidence":            confidence,
        "conditions_detected":   conditions,
        "rationale":             rationale,
        "recommendations":       recs,
        "referral_recommendation": {
            "destination": destination,
            "urgency":     urgency,
            "transport":   transport,
        },
    }


@router.post("/assess", summary="Flutter Worker-Mode CDSS Assessment")
async def assess_patient(req: FlutterAssessmentRequest):
    """
    Flutter WorkerFlowPage endpoint. Accepts: bp_systolic, bp_diastolic, muac_cm,
    hb_gdl, fhr_bpm, oedema, headache, bleeding, convulsions, reduced_foetal_movement,
    is_neonate, birth_weight_kg, hypothermia, poor_feeding, jaundice, language.
    Returns: risk_level, conditions_detected (List[str]), rationale (List[str]),
             recommendations (List[str]), referral_recommendation, confidence.
    """
    return _assess_flutter_vitals(req)


@router.post("/analyse-voice", summary="Acoustic Stress Detection from Audio")
async def analyse_voice(audio: UploadFile = File(...)):
    """
    Upload a WAV/OGG audio clip. Returns acoustic biomarkers and stress score.
    Extracts: MFCC, Pitch (F0), RMS Energy, Zero-Crossing Rate.
    Triggers emergency flag if stress_score >= 0.5.
    """
    from services.acoustic_analysis import acoustic_service

    audio_bytes = await audio.read()
    return acoustic_service.analyse_bytes(audio_bytes)


@router.post("/analyse-text", summary="Text-Proxy Stress Detection (IVR fallback)")
async def analyse_text(req: TextStressRequest):
    """
    When audio is unavailable (text-only IVR callback), estimates vocal stress from transcribed text.
    Looks for linguistic stress markers (emergency words, CAPS, exclamations).
    """
    from services.acoustic_analysis import acoustic_service

    return acoustic_service.analyse_transcript_proxy(req.transcript)
