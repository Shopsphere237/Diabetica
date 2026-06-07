"""
email_verification_router.py
────────────────────────────
Pre-signup email verification — proves the address is real and reachable
before the Firebase account is created.

  POST /api/auth/send-verification-code   → generate & email a 6-digit code
  POST /api/auth/verify-email-code        → check the code, mark email verified

Codes live in the Mongo collection ``email_verifications`` (separate from the
password-reset OTPs). This router never touches Firebase, so it imposes no
Firebase Admin key requirement — "email already registered" is enforced
client-side by createUserWithEmailAndPassword.
"""

from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException
from pymongo.database import Database
from pydantic import BaseModel

from app.config.db import get_db
from app.utils.email import generate_otp, send_otp_email

router = APIRouter()

CODE_EXPIRY_MINUTES = 10


class SendCodeRequest(BaseModel):
    email: str


class VerifyCodeRequest(BaseModel):
    email: str
    code: str


@router.post("/send-verification-code")
def send_verification_code(body: SendCodeRequest, db: Database = Depends(get_db)):
    """Generate a 6-digit code, store it, and email it to the address."""
    email = body.email.lower().strip()
    if "@" not in email:
        raise HTTPException(status_code=400, detail="Enter a valid email address.")

    code = generate_otp()
    expiry = datetime.now(timezone.utc) + timedelta(minutes=CODE_EXPIRY_MINUTES)

    db["email_verifications"].update_one(
        {"email": email},
        {"$set": {"code": code, "expires_at": expiry, "verified": False}},
        upsert=True,
    )

    try:
        send_otp_email(
            email, code,
            subject="Diabetica — Verify Your Email",
            intro="Confirm your email to finish creating your account.",
            expiry_minutes=CODE_EXPIRY_MINUTES,
        )
    except Exception as e:
        print(f"[ERROR] Failed to send verification code to {email}: {e!r}")
        raise HTTPException(
            status_code=502,
            detail="Could not send the verification email right now. Please try again.",
        )

    return {"message": "Verification code sent."}


@router.post("/verify-email-code")
def verify_email_code(body: VerifyCodeRequest, db: Database = Depends(get_db)):
    """Validate the code and mark the email verified."""
    email = body.email.lower().strip()
    record = db["email_verifications"].find_one(
        {"email": email, "code": body.code.strip()}
    )

    if not record:
        raise HTTPException(status_code=400, detail="Invalid or expired code.")

    if datetime.now(timezone.utc) > record["expires_at"].replace(tzinfo=timezone.utc):
        raise HTTPException(status_code=400, detail="Code has expired. Request a new one.")

    db["email_verifications"].update_one(
        {"_id": record["_id"]}, {"$set": {"verified": True}}
    )

    return {"verified": True}
