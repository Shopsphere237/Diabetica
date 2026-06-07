"""
firebase_admin.py
─────────────────
Lazily initializes the Firebase Admin SDK and exposes the auth module.

Used for password reset: the OTP flow stays on this backend, but the actual
password change must happen in Firebase Auth (the source of truth for users).

Initialization is lazy on purpose — the backend (and the /api/predict model
endpoint) must boot even if the service-account key isn't present yet. The key
is only needed when a password-reset request actually runs.

Requires a service-account key JSON. Point FIREBASE_ADMIN_CREDENTIALS at it,
or drop it next to the backend as `firebase_admin.json` (default).
"""

import json
import os

import firebase_admin
from firebase_admin import credentials, auth as _fb_auth

# Local dev: a JSON file on disk. Cloud (Hugging Face): paste the full
# service-account JSON into the FIREBASE_ADMIN_JSON secret instead of a file.
_CRED_PATH = os.getenv(
    "FIREBASE_ADMIN_CREDENTIALS",
    os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(__file__))),
                 "firebase_admin.json"),
)
_CRED_JSON = os.getenv("FIREBASE_ADMIN_JSON")


def get_auth():
    """Return the Firebase Admin auth module, initializing the app on first use."""
    if not firebase_admin._apps:
        if _CRED_JSON:
            cred = credentials.Certificate(json.loads(_CRED_JSON))
        elif os.path.exists(_CRED_PATH):
            cred = credentials.Certificate(_CRED_PATH)
        else:
            raise RuntimeError(
                "Firebase Admin key missing. Set the FIREBASE_ADMIN_JSON env "
                "var (full service-account JSON) or place firebase_admin.json "
                "on disk."
            )
        firebase_admin.initialize_app(cred)
    return _fb_auth
