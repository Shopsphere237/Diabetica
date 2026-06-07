from pydantic import BaseModel, EmailStr, Field


# ── Request bodies ─────────────────────────────────────────────────────────────

class SignupRequest(BaseModel):
    name: str = Field(..., min_length=1, description="Full name of the user")
    email: EmailStr
    password: str = Field(..., min_length=6, description="Minimum 6 characters")


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(..., min_length=1)


# ── Response bodies ─────────────────────────────────────────────────────────────

class UserPublic(BaseModel):
    id: str
    name: str
    email: str


class SignupResponse(BaseModel):
    message: str
    user_id: str


class LoginResponse(BaseModel):
    access_token: str
    token_type: str
    user: UserPublic
