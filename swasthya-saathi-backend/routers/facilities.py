"""routers/facilities.py — /api/v1/facilities/* endpoints"""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from database import get_db
from models.citizen import FacilityRequest, FacilityResponse
from services.facility_service import find_nearest

router = APIRouter()


@router.post("/nearest")
async def nearest_facility(request: FacilityRequest, db: Session = Depends(get_db)):
    """Find nearest health facilities by GPS coordinates.
    Returns flat voice_direction_hi/mr/ta/en fields that Flutter reads as
    f['voice_direction_$lang'] in the _facilityCard() widget.
    """
    facilities = find_nearest(
        latitude=request.latitude,
        longitude=request.longitude,
        language=request.language,
        db=db,
        facility_type=request.facility_type,
        radius_km=request.radius_km,
    )
    return {"facilities": facilities, "total_found": len(facilities)}

