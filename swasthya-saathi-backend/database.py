"""
database.py — SQLAlchemy Database Setup for Swasthya Saathi AI
Creates all tables and provides session management.
"""

import json
import math
import random
import string
from datetime import datetime, timezone
from sqlalchemy import (
    create_engine, Column, String, Integer, Float, Boolean,
    DateTime, Text, JSON
)
from sqlalchemy.orm import DeclarativeBase, sessionmaker, Session
from config import DATABASE_URL, SCHEMES_SEED_FILE, FACILITIES_MH_FILE, FACILITIES_TN_FILE
import os

engine = create_engine(DATABASE_URL, connect_args={"check_same_thread": False})
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


class Base(DeclarativeBase):
    pass


# ─── ORM Models ───────────────────────────────────────────────────────────────

class Scheme(Base):
    __tablename__ = "schemes"
    id = Column(String, primary_key=True)
    name_en = Column(String, nullable=False)
    name_hi = Column(String)
    name_mr = Column(String)
    name_ta = Column(String)
    eligibility_rules = Column(JSON)          # JSON dict of rules
    documents_required = Column(JSON)         # list of docs
    benefit_en = Column(Text)
    benefit_hi = Column(Text)
    benefit_mr = Column(Text)
    enrollment_steps_en = Column(JSON)
    enrollment_steps_hi = Column(JSON)
    enrollment_steps_mr = Column(JSON)
    website = Column(String)
    scheme_type = Column(String)              # maternal|child|nutrition|general


class Facility(Base):
    __tablename__ = "facilities"
    id = Column(String, primary_key=True)
    name = Column(String, nullable=False)
    facility_type = Column(String)            # PHC|CHC|DH|SC (sub-centre)
    district = Column(String)
    state = Column(String)                    # MH|TN
    latitude = Column(Float)
    longitude = Column(Float)
    phone = Column(String)
    services = Column(JSON)                   # list of services
    address = Column(Text)
    voice_direction_hi = Column(Text)
    voice_direction_mr = Column(Text)
    voice_direction_ta = Column(Text)


class Patient(Base):
    __tablename__ = "patients"
    id = Column(String, primary_key=True)     # mock ABHA ID
    name = Column(String)
    age = Column(Integer)
    gender = Column(String)
    village = Column(String)
    district = Column(String)
    state = Column(String)
    phone = Column(String)
    weeks_gestation = Column(Integer)
    is_pregnant = Column(Boolean, default=False)
    has_newborn = Column(Boolean, default=False)
    income_category = Column(String)          # bpl|apl|general
    aadhaar_available = Column(Boolean)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc))
    metadata_ = Column(JSON)                  # flexible extra fields


class Visit(Base):
    __tablename__ = "visits"
    id = Column(String, primary_key=True)
    patient_id = Column(String, nullable=False)
    visit_date = Column(DateTime, default=lambda: datetime.now(timezone.utc))
    vitals = Column(JSON)                    # bp, muac, fhr, hb, etc.
    notes = Column(Text)
    worker_id = Column(String)              # ANM/MO identifier
    facility_id = Column(String)


class Escalation(Base):
    __tablename__ = "escalations"
    id = Column(String, primary_key=True)
    citizen_data = Column(JSON)             # from PS11 voice navigator
    symptoms_reported = Column(JSON)
    escalation_reason = Column(String)
    status = Column(String, default="PENDING")  # PENDING|ACKNOWLEDGED|RESOLVED
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc))
    resolved_at = Column(DateTime)


# ─── DB Session Dependency ────────────────────────────────────────────────────

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def generate_id(prefix: str = "", length: int = 8) -> str:
    chars = string.ascii_uppercase + string.digits
    suffix = ''.join(random.choices(chars, k=length))
    return f"{prefix}-{suffix}" if prefix else suffix


# ─── Table Creation ───────────────────────────────────────────────────────────

def create_tables():
    Base.metadata.create_all(bind=engine)


# ─── Seed Helper ──────────────────────────────────────────────────────────────

def seed_from_json():
    db: Session = SessionLocal()
    try:
        # Seed schemes
        if db.query(Scheme).count() == 0:
            if os.path.exists(SCHEMES_SEED_FILE):
                with open(SCHEMES_SEED_FILE, encoding="utf-8") as f:
                    schemes = json.load(f)
                for s in schemes:
                    db.add(Scheme(**s))
                db.commit()
                print(f"[DB] Seeded {len(schemes)} schemes")

        # Seed facilities (MH + TN)
        if db.query(Facility).count() == 0:
            for fpath in [FACILITIES_MH_FILE, FACILITIES_TN_FILE]:
                if os.path.exists(fpath):
                    with open(fpath, encoding="utf-8") as f:
                        facilities = json.load(f)
                    for fac in facilities:
                        db.add(Facility(**fac))
                    db.commit()
                    print(f"[DB] Seeded {len(facilities)} facilities from {fpath}")
    finally:
        db.close()
