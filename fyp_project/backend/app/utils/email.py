"""
email.py
────────
Shared transactional email sender used by the OTP flows (password reset +
signup email verification).

Sends via the Brevo HTTP API (https://api.brevo.com/v3/smtp/email) over HTTPS,
because Hugging Face Spaces blocks outbound SMTP ports. Reads creds from env:
  BREVO_API_KEY  — Brevo API key (SMTP & API → API Keys)
  SENDER_EMAIL   — a verified Brevo sender address
  SENDER_NAME    — optional display name (default "Diabetica")

If creds are missing, falls back to printing the code to the console so local
testing works without a provider. If creds ARE set but sending fails, the error
is raised so the caller can surface a real failure.
"""

import os
import random
import string

import requests

BREVO_API_KEY = os.getenv("BREVO_API_KEY", "")
SENDER_EMAIL = os.getenv("SENDER_EMAIL", "")
SENDER_NAME = os.getenv("SENDER_NAME", "Diabetica")

_BREVO_URL = "https://api.brevo.com/v3/smtp/email"


def generate_otp(length: int = 6) -> str:
    """Return a numeric OTP of the given length."""
    return "".join(random.choices(string.digits, k=length))


def smtp_configured() -> bool:
    """True when the email provider is configured (key + verified sender)."""
    return bool(BREVO_API_KEY and SENDER_EMAIL)


def _otp_html(title: str, intro: str, otp: str, expiry_minutes: int) -> str:
    return f"""
    <html><body style="font-family:Arial,sans-serif;background:#f4f4f4;padding:20px;">
      <div style="max-width:480px;margin:auto;background:#fff;border-radius:16px;
                  padding:32px;box-shadow:0 2px 12px rgba(0,0,0,0.08);">
        <h2 style="color:#137FEC;margin-bottom:8px;">Diabetica</h2>
        <p style="color:#444;font-size:15px;">
          {intro} Use the code below — it expires in
          <strong>{expiry_minutes} minutes</strong>.
        </p>
        <div style="text-align:center;margin:32px 0;">
          <span style="font-size:42px;font-weight:700;letter-spacing:8px;
                       color:#137FEC;">{otp}</span>
        </div>
        <p style="color:#888;font-size:13px;">
          If you didn't request this, you can safely ignore this email.
        </p>
      </div>
    </body></html>
    """


def send_otp_email(to_email: str, otp: str, subject: str, intro: str,
                   expiry_minutes: int) -> None:
    """
    Email an OTP via the Brevo HTTP API.

    Raises on send failure when configured. When creds are absent, prints the
    OTP to the console (dev mode) and returns without raising.
    """
    if not smtp_configured():
        print(f"[DEV] OTP for {to_email}: {otp}  ({subject})")
        return

    payload = {
        "sender": {"email": SENDER_EMAIL, "name": SENDER_NAME},
        "to": [{"email": to_email}],
        "subject": subject,
        "htmlContent": _otp_html(subject, intro, otp, expiry_minutes),
    }
    headers = {
        "api-key": BREVO_API_KEY,
        "content-type": "application/json",
        "accept": "application/json",
    }

    resp = requests.post(_BREVO_URL, json=payload, headers=headers, timeout=15)
    if resp.status_code >= 300:
        # Surface the provider's error so the route can return a real failure.
        raise RuntimeError(
            f"Brevo send failed ({resp.status_code}): {resp.text}")
