"""
forgot_password_router.py
─────────────────────────
Three-step email-based password reset:

  POST /api/auth/forgot-password        → generate & email a 6-digit OTP
  POST /api/auth/verify-otp             → verify OTP, return a short-lived reset token
  POST /api/auth/reset-password         → use reset token to set new password
"""

from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from pymongo.database import Database
from pydantic import BaseModel

from app.config.db import get_db
from app.config.firebase_admin import get_auth
from app.utils.auth import create_access_token
from app.utils.email import generate_otp, send_otp_email, smtp_configured

router = APIRouter()

# ── Config ────────────────────────────────────────────────────────────────────
OTP_EXPIRY_MINUTES = 10


# ── Schemas ───────────────────────────────────────────────────────────────────

class ForgotPasswordRequest(BaseModel):
    email: str

class VerifyOTPRequest(BaseModel):
    email: str
    otp: str

class ResetPasswordRequest(BaseModel):
    reset_token: str
    new_password: str


# ── Routes ────────────────────────────────────────────────────────────────────

@router.post("/forgot-password")
def forgot_password(body: ForgotPasswordRequest, db: Database = Depends(get_db)):
    """Generate a 6-digit OTP, store it, and email it to the user."""
    email = body.email.lower().strip()
    # Verify the user exists in Firebase Auth (source of truth for users).
    try:
        get_auth().get_user_by_email(email)
    except Exception:
        # Always return success to prevent email enumeration
        return {"message": "If that email is registered, a reset code has been sent."}

    otp = generate_otp()
    expiry = datetime.now(timezone.utc) + timedelta(minutes=OTP_EXPIRY_MINUTES)

    db["password_reset_otps"].update_one(
        {"email": email},
        {"$set": {"otp": otp, "expires_at": expiry, "used": False}},
        upsert=True,
    )

    try:
        send_otp_email(
            email, otp,
            subject="Diabetica — Password Reset Code",
            intro="You requested a password reset.",
            expiry_minutes=OTP_EXPIRY_MINUTES,
        )
    except Exception as e:
        # SMTP is configured but delivery failed — surface a real error so the
        # user retries instead of waiting for an email that never arrives.
        print(f"[ERROR] Failed to send reset OTP to {email}: {e!r}")
        raise HTTPException(
            status_code=502,
            detail="Could not send the reset email right now. Please try again.",
        )

    return {"message": "If that email is registered, a reset code has been sent."}


@router.post("/verify-otp")
def verify_otp(body: VerifyOTPRequest, db: Database = Depends(get_db)):
    """Verify the OTP and return a short-lived reset token."""
    email = body.email.lower().strip()
    record = db["password_reset_otps"].find_one(
        {"email": email, "otp": body.otp, "used": False}
    )

    if not record:
        raise HTTPException(status_code=400, detail="Invalid or expired code.")

    if datetime.now(timezone.utc) > record["expires_at"].replace(tzinfo=timezone.utc):
        raise HTTPException(status_code=400, detail="Code has expired. Request a new one.")

    # Mark as used immediately
    db["password_reset_otps"].update_one(
        {"_id": record["_id"]}, {"$set": {"used": True}}
    )

    # Issue a short-lived reset token (5 min)
    reset_token = create_access_token(
        {"email": email, "purpose": "password_reset"},
        expires_delta=timedelta(minutes=5),
    )
    return {"reset_token": reset_token}


@router.post("/reset-password")
def reset_password(body: ResetPasswordRequest, db: Database = Depends(get_db)):
    """Use the reset token to set a new password in Firebase Auth."""
    from jose import jwt, JWTError
    from app.utils.auth import SECRET_KEY, ALGORITHM

    try:
        payload = jwt.decode(body.reset_token, SECRET_KEY, algorithms=[ALGORITHM])
    except JWTError:
        raise HTTPException(status_code=400, detail="Invalid or expired reset link.")

    if payload.get("purpose") != "password_reset":
        raise HTTPException(status_code=400, detail="Invalid token purpose.")

    email = payload.get("email")
    if not email:
        raise HTTPException(status_code=400, detail="Invalid token.")

    if len(body.new_password) < 6:
        raise HTTPException(status_code=400, detail="Password must be at least 6 characters.")

    # Update the password in Firebase Auth (source of truth for users).
    try:
        fb_auth = get_auth()
        fb_user = fb_auth.get_user_by_email(email)
        fb_auth.update_user(fb_user.uid, password=body.new_password)
    except Exception:
        raise HTTPException(status_code=404, detail="User not found.")

    return {"message": "Password reset successfully. You can now sign in."}
