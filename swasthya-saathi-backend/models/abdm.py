"""models/abdm.py — ABDM-Compatible FHIR-Inspired Models"""
from pydantic import BaseModel
from typing import Optional, List, Dict, Any


class PatientCreateRequest(BaseModel):
    name: str
    age: int
    gender: str                             # "female"|"male"|"other"
    village: Optional[str] = None
    district: Optional[str] = None
    state: Optional[str] = "MH"
    phone: Optional[str] = None
    is_pregnant: bool = False
    weeks_gestation: Optional[int] = None
    has_newborn: bool = False
    income_category: Optional[str] = None  # "bpl"|"apl"|"general"
    aadhaar_available: bool = False
    metadata: Optional[Dict[str, Any]] = {}


class PatientResponse(BaseModel):
    patient_id: str                         # Mock ABHA ID
    name: str
    age: int
    abha_id: str
    created_at: str


class VisitRecordRequest(BaseModel):
    patient_id: str
    vitals: Dict[str, Any]
    cdss_result: Optional[Dict[str, Any]] = None
    referral_decision: Optional[str] = None
    notes: Optional[str] = None
    worker_id: Optional[str] = None
    facility_id: Optional[str] = None


class VisitResponse(BaseModel):
    visit_id: str
    patient_id: str
    visit_date: str


class PatientHistoryResponse(BaseModel):
    patient_id: str
    name: str
    visits: List[Dict[str, Any]]
    total_visits: int


class FHIRBundleResponse(BaseModel):
    resourceType: str = "Bundle"
    type: str = "collection"
    entry: List[Dict[str, Any]]
    patient_id: str
