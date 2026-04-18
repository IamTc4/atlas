"""models/citizen.py — PS11 Citizen Mode Pydantic Models"""
from pydantic import BaseModel, Field, model_validator
from typing import Optional, List, Dict, Any


class CitizenProfile(BaseModel):
    age: Optional[int] = None
    gender: Optional[str] = None                # "female"|"male"|"other"
    pregnant: Optional[bool] = None
    is_pregnant: Optional[bool] = None          # Flutter sends this alias
    weeks_gestation: Optional[int] = None
    has_newborn: Optional[bool] = None          # newborn < 28 days
    income_category: Optional[str] = None       # "bpl"|"apl"|"general"
    income_bpl: Optional[bool] = None           # Flutter boolean alias
    state: Optional[str] = None                 # "MH"|"TN"|"UP" etc.
    district: Optional[str] = None
    aadhaar_available: Optional[bool] = None
    muac_cm: Optional[float] = None
    symptoms: Optional[List[str]] = []
    language: str = "hi"

    @model_validator(mode="after")
    def normalise_fields(self) -> "CitizenProfile":
        # Normalise is_pregnant → pregnant
        if self.is_pregnant is not None and self.pregnant is None:
            self.pregnant = self.is_pregnant
        # Normalise income_bpl → income_category
        if self.income_bpl is True and self.income_category is None:
            self.income_category = "bpl"
        return self


class SchemeMatchRequest(CitizenProfile):
    pass


class SchemeStep(BaseModel):
    step_number: int
    instruction: str
    document_needed: Optional[str] = None


class SchemeResult(BaseModel):
    scheme_id: str
    name: str
    name_local: Optional[str] = None
    eligibility_reason: str
    benefit_summary: str
    documents_required: List[str]
    enrollment_steps: List[str]
    priority: str          # "HIGH"|"MEDIUM"|"LOW"
    website: Optional[str] = None


class SchemeMatchResponse(BaseModel):
    schemes: List[SchemeResult]
    total_found: int
    citizen_language: str
    summary_text: str       # read aloud via TTS


class FacilityRequest(BaseModel):
    latitude: float
    longitude: float
    facility_type: Optional[str] = None    # "PHC"|"CHC"|"DH"|"SC"
    radius_km: float = 50.0
    language: str = "hi"


class FacilityResult(BaseModel):
    id: str
    name: str
    facility_type: str
    distance_km: float
    address: str
    phone: Optional[str] = None
    services: List[str] = []
    voice_direction: Dict[str, str] = {}


class FacilityResponse(BaseModel):
    facilities: List[FacilityResult]
    total_found: int


class EntitlementSummaryRequest(BaseModel):
    citizen_profile: CitizenProfile
    schemes: List[SchemeResult]
    nearest_facility: Optional[FacilityResult] = None
    language: str = "hi"


class EntitlementSummaryResponse(BaseModel):
    pdf_base64: str
    whatsapp_text: str
    language: str
