"""
auth.py — Production Authentication
- bcrypt password hashing (no plain-text passwords ever)
- JWT with proper expiry (access: 8h, refresh: 30d)
- Role-based: citizen | asha | anm | admin
"""

import os
import logging
from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel, EmailStr, field_validator
from sqlalchemy import Column, String, Boolean, DateTime, Text
from sqlalchemy.orm import Session

from database import Base, get_db, generate_id, engine

logger = logging.getLogger("auth")

# ── Config from environment (.env file) ─────────────────────────────────────
JWT_SECRET     = os.getenv("JWT_SECRET", "CHANGE_THIS_IN_PRODUCTION_USE_32_CHAR_KEY")
JWT_ALGORITHM  = "HS256"
ACCESS_EXPIRE  = int(os.getenv("JWT_ACCESS_EXPIRE_HOURS", "8"))    # hours
REFRESH_EXPIRE = int(os.getenv("JWT_REFRESH_EXPIRE_DAYS",  "30"))  # days

VALID_ROLES = {"citizen", "asha", "anm", "admin"}

# ── User ORM (add to users table) ────────────────────────────────────────────
class User(Base):
    __tablename__ = "users"
    id            = Column(String, primary_key=True)
    name          = Column(String, nullable=False)
    phone         = Column(String, unique=True, nullable=False)
    email         = Column(String, unique=True, nullable=True)
    password_hash = Column(String, nullable=False)   # bcrypt hash ONLY
    role          = Column(String, default="citizen") # citizen|asha|anm|admin
    district      = Column(String)
    state         = Column(String)
    is_active     = Column(Boolean, default=True)
    created_at    = Column(DateTime, default=lambda: datetime.now(timezone.utc))
    last_login    = Column(DateTime)


def create_user_table():
    Base.metadata.create_all(bind=engine)


# ── bcrypt helpers ────────────────────────────────────────────────────────────
def hash_password(plain: str) -> str:
    """Hash password with bcrypt (work factor 12)."""
    try:
        import bcrypt
        return bcrypt.hashpw(plain.encode("utf-8"), bcrypt.gensalt(rounds=12)).decode("utf-8")
    except ImportError:
        raise RuntimeError("Install bcrypt: pip install bcrypt")


def verify_password(plain: str, hashed: str) -> bool:
    """Constant-time bcrypt comparison."""
    try:
        import bcrypt
        return bcrypt.checkpw(plain.encode("utf-8"), hashed.encode("utf-8"))
    except ImportError:
        raise RuntimeError("Install bcrypt: pip install bcrypt")


# ── JWT helpers ───────────────────────────────────────────────────────────────
def create_token(user_id: str, role: str, token_type: str = "access") -> str:
    """Create signed JWT with strict expiry."""
    try:
        from jose import jwt
    except ImportError:
        raise RuntimeError("Install python-jose: pip install python-jose")

    if token_type == "access":
        expire = datetime.now(timezone.utc) + timedelta(hours=ACCESS_EXPIRE)
    else:
        expire = datetime.now(timezone.utc) + timedelta(days=REFRESH_EXPIRE)

    payload = {
        "sub":  user_id,
        "role": role,
        "type": token_type,
        "iat":  datetime.now(timezone.utc),
        "exp":  expire,
    }
    return jwt.encode(payload, JWT_SECRET, algorithm=JWT_ALGORITHM)


def decode_token(token: str) -> dict:
    """Decode and validate JWT. Raises HTTPException on failure."""
    try:
        from jose import jwt, JWTError, ExpiredSignatureError
    except ImportError:
        raise RuntimeError("Install python-jose")

    try:
        payload = jwt.decode(token, JWT_SECRET, algorithms=[JWT_ALGORITHM])
        return payload
    except ExpiredSignatureError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token expired. Please log in again.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    except JWTError as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid token: {str(e)}",
            headers={"WWW-Authenticate": "Bearer"},
        )


# ── FastAPI dependency — get current user ────────────────────────────────────
security = HTTPBearer()

def get_current_user(
    credentials: HTTPAuthorizationCredentials = Depends(security),
    db: Session = Depends(get_db),
) -> User:
    """Validate Bearer token and return User object."""
    payload = decode_token(credentials.credentials)
    if payload.get("type") != "access":
        raise HTTPException(401, "Use access token, not refresh token")

    user = db.query(User).filter(User.id == payload["sub"]).first()
    if not user or not user.is_active:
        raise HTTPException(401, "User not found or deactivated")
    return user


def require_role(*roles: str):
    """Dependency factory for role-based access control."""
    def checker(user: User = Depends(get_current_user)) -> User:
        if user.role not in roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Requires role: {list(roles)}. Your role: {user.role}",
            )
        return user
    return checker


# ── Pydantic Schemas ─────────────────────────────────────────────────────────
class RegisterRequest(BaseModel):
    name:     str
    phone:    str
    password: str
    role:     str = "citizen"
    district: Optional[str] = None
    state:    Optional[str] = None

    @field_validator("phone")
    @classmethod
    def validate_phone(cls, v):
        digits = v.replace("+91", "").replace("-", "").replace(" ", "")
        if not digits.isdigit() or len(digits) != 10:
            raise ValueError("Phone must be 10 digits")
        return digits

    @field_validator("password")
    @classmethod
    def validate_password(cls, v):
        if len(v) < 8:
            raise ValueError("Password must be at least 8 characters")
        return v

    @field_validator("role")
    @classmethod
    def validate_role(cls, v):
        if v not in VALID_ROLES:
            raise ValueError(f"Role must be one of {VALID_ROLES}")
        return v


class LoginRequest(BaseModel):
    phone:    str
    password: str


class TokenResponse(BaseModel):
    access_token:  str
    refresh_token: str
    token_type:    str = "bearer"
    expires_in:    int     # seconds
    user_id:       str
    role:          str
    name:          str


# ── Auth Router ───────────────────────────────────────────────────────────────
router = APIRouter()


@router.post("/register", response_model=TokenResponse, status_code=201)
def register(req: RegisterRequest, db: Session = Depends(get_db)):
    """Register new user with bcrypt-hashed password."""
    existing = db.query(User).filter(User.phone == req.phone).first()
    if existing:
        raise HTTPException(409, "Phone number already registered")

    user = User(
        id            = generate_id("USR"),
        name          = req.name,
        phone         = req.phone,
        password_hash = hash_password(req.password),
        role          = req.role,
        district      = req.district,
        state         = req.state,
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    logger.info(f"New user registered: {user.id} role={user.role}")

    return TokenResponse(
        access_token  = create_token(user.id, user.role, "access"),
        refresh_token = create_token(user.id, user.role, "refresh"),
        expires_in    = ACCESS_EXPIRE * 3600,
        user_id       = user.id,
        role          = user.role,
        name          = user.name,
    )


@router.post("/login", response_model=TokenResponse)
def login(req: LoginRequest, db: Session = Depends(get_db)):
    """Login with phone + password. Never reveal which field is wrong."""
    user = db.query(User).filter(User.phone == req.phone).first()

    # Always run verify_password even if user not found (prevents timing attack)
    dummy_hash = "$2b$12$KIXtTp.NVN5Hiz0xZ.F6pernDRCn3x8CXSuH6wLM3Q/r6OeEMDo5G"
    password_ok = verify_password(req.password, user.password_hash if user else dummy_hash)

    if not user or not password_ok or not user.is_active:
        raise HTTPException(401, "Invalid credentials")

    # Update last login
    user.last_login = datetime.now(timezone.utc)
    db.commit()

    logger.info(f"Login: {user.id} role={user.role}")

    return TokenResponse(
        access_token  = create_token(user.id, user.role, "access"),
        refresh_token = create_token(user.id, user.role, "refresh"),
        expires_in    = ACCESS_EXPIRE * 3600,
        user_id       = user.id,
        role          = user.role,
        name          = user.name,
    )


@router.post("/refresh", response_model=TokenResponse)
def refresh_tokens(
    credentials: HTTPAuthorizationCredentials = Depends(security),
    db: Session = Depends(get_db),
):
    """Exchange refresh token for new access + refresh tokens."""
    payload = decode_token(credentials.credentials)
    if payload.get("type") != "refresh":
        raise HTTPException(401, "Use refresh token here")

    user = db.query(User).filter(User.id == payload["sub"]).first()
    if not user or not user.is_active:
        raise HTTPException(401, "User not found")

    return TokenResponse(
        access_token  = create_token(user.id, user.role, "access"),
        refresh_token = create_token(user.id, user.role, "refresh"),
        expires_in    = ACCESS_EXPIRE * 3600,
        user_id       = user.id,
        role          = user.role,
        name          = user.name,
    )


@router.get("/me")
def get_me(user: User = Depends(get_current_user)):
    """Return current user profile."""
    return {
        "user_id":  user.id,
        "name":     user.name,
        "phone":    user.phone,
        "role":     user.role,
        "district": user.district,
        "state":    user.state,
    }
