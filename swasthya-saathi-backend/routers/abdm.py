"""routers/abdm.py — /api/v1/abdm/* endpoints (ABDM-Compatible Data Layer)"""
import uuid
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database import get_db, Patient, Visit, generate_id
from models.abdm import (
    PatientCreateRequest, PatientResponse,
    VisitRecordRequest, VisitResponse,
    PatientHistoryResponse, FHIRBundleResponse
)

router = APIRouter()


@router.post("/patient/create", response_model=PatientResponse)
async def create_patient(request: PatientCreateRequest, db: Session = Depends(get_db)):
    """Create patient with mock ABHA ID. ABDM-compatible."""
    abha_id = f"ABHA-{generate_id('', 4)}-{generate_id('', 4)}-{generate_id('', 4)}"
    patient = Patient(
        id=abha_id,
        name=request.name,
        age=request.age,
        gender=request.gender,
        village=request.village,
        district=request.district,
        state=request.state,
        phone=request.phone,
        is_pregnant=request.is_pregnant,
        weeks_gestation=request.weeks_gestation,
        has_newborn=request.has_newborn,
        income_category=request.income_category,
        aadhaar_available=request.aadhaar_available,
        metadata_=request.metadata or {},
    )
    db.add(patient)
    db.commit()
    return PatientResponse(
        patient_id=abha_id,
        name=request.name,
        age=request.age,
        abha_id=abha_id,
        created_at=datetime.now(timezone.utc).isoformat(),
    )


@router.post("/visit/record", response_model=VisitResponse)
async def record_visit(request: VisitRecordRequest, db: Session = Depends(get_db)):
    """Record a clinical visit with vitals, CDSS result, and referral decision."""
    patient = db.query(Patient).filter(Patient.id == request.patient_id).first()
    if not patient:
        raise HTTPException(404, f"Patient {request.patient_id} not found")

    # Merge CDSS + referral into notes since Visit table only has vitals + notes
    notes_combined = request.notes or ""
    if hasattr(request, "cdss_result") and request.cdss_result:
        notes_combined += f" | CDSS: {request.cdss_result}"
    if hasattr(request, "referral_decision") and request.referral_decision:
        notes_combined += f" | Referral: {request.referral_decision}"

    visit = Visit(
        id=generate_id("VST"),
        patient_id=request.patient_id,
        vitals=request.vitals,
        notes=notes_combined or None,
        worker_id=request.worker_id,
        facility_id=request.facility_id,
    )
    db.add(visit)
    db.commit()
    return VisitResponse(
        visit_id=visit.id,
        patient_id=request.patient_id,
        visit_date=visit.visit_date.isoformat(),
    )


@router.get("/patient/{patient_id}/history", response_model=PatientHistoryResponse)
async def get_patient_history(patient_id: str, db: Session = Depends(get_db)):
    """Get full visit history for a patient."""
    patient = db.query(Patient).filter(Patient.id == patient_id).first()
    if not patient:
        raise HTTPException(404, f"Patient {patient_id} not found")
    
    visits = db.query(Visit).filter(Visit.patient_id == patient_id)\
        .order_by(Visit.visit_date.desc()).all()
    
    visit_list = [
        {
            "visit_id": v.id,
            "visit_date": v.visit_date.isoformat(),
            "vitals": v.vitals,
            "cdss_result": v.cdss_result,
            "referral_decision": v.referral_decision,
            "notes": v.notes,
        }
        for v in visits
    ]
    return PatientHistoryResponse(
        patient_id=patient_id,
        name=patient.name,
        visits=visit_list,
        total_visits=len(visit_list),
    )


@router.get("/export/{patient_id}", response_model=FHIRBundleResponse)
async def export_fhir(patient_id: str, db: Session = Depends(get_db)):
    """Export patient data as FHIR R4 Bundle (demo-compatible)."""
    patient = db.query(Patient).filter(Patient.id == patient_id).first()
    if not patient:
        raise HTTPException(404, f"Patient {patient_id} not found")
    
    visits = db.query(Visit).filter(Visit.patient_id == patient_id).all()
    
    # FHIR Patient resource
    patient_resource = {
        "resourceType": "Patient",
        "id": patient_id,
        "identifier": [{"system": "https://healthid.ndhm.gov.in", "value": patient_id}],
        "name": [{"text": patient.name}],
        "gender": patient.gender,
        "address": [{"district": patient.district, "state": patient.state}],
        "meta": {"profile": ["https://nrces.in/ndhm/fhir/r4/StructureDefinition/Patient"]},
    }
    
    entries = [{"resource": patient_resource}]
    
    # FHIR Observation per visit
    for i, v in enumerate(visits):
        vitals = v.vitals or {}
        if vitals.get("bp_systolic"):
            entries.append({
                "resource": {
                    "resourceType": "Observation",
                    "id": f"{v.id}-bp",
                    "status": "final",
                    "code": {"coding": [{"system": "http://loinc.org", "code": "55284-4", "display": "Blood pressure systolic and diastolic"}]},
                    "subject": {"reference": f"Patient/{patient_id}"},
                    "effectiveDateTime": v.visit_date.isoformat(),
                    "component": [
                        {"code": {"coding": [{"code": "8480-6", "display": "Systolic BP"}]},
                         "valueQuantity": {"value": vitals["bp_systolic"], "unit": "mmHg"}},
                        {"code": {"coding": [{"code": "8462-4", "display": "Diastolic BP"}]},
                         "valueQuantity": {"value": vitals.get("bp_diastolic"), "unit": "mmHg"}},
                    ]
                }
            })
    
    return FHIRBundleResponse(
        resourceType="Bundle",
        type="collection",
        entry=entries,
        patient_id=patient_id,
    )
