from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from pymongo.database import Database
from app.config.db import get_db
from app.utils.auth import create_access_token, hash_password
from pydantic import BaseModel
import requests as req_lib

router = APIRouter()

GOOGLE_TOKEN_INFO_URL = "https://oauth2.googleapis.com/tokeninfo"


class GoogleAuthRequest(BaseModel):
    token: str  # Google access_token from the client


@router.post("/google")
def google_login(body: GoogleAuthRequest, db: Database = Depends(get_db)):
    """
    Verify a Google OAuth access_token, create or find the user in MongoDB,
    and return a JWT the app can use for all subsequent API calls.
    """
    # Verify token with Google
    r = req_lib.get(GOOGLE_TOKEN_INFO_URL, params={"access_token": body.token})
    if r.status_code != 200:
        raise HTTPException(status_code=401, detail="Invalid Google token")

    info = r.json()
    email = info.get("email")
    name = info.get("name") or email.split("@")[0]
    google_id = info.get("sub")

    if not email:
        raise HTTPException(status_code=400, detail="Could not retrieve email from Google")

    # Find or create user
    user = db["users"].find_one({"email": email})
    if not user:
        user_doc = {
            "name": name,
            "email": email,
            "google_id": google_id,
            "password": hash_password(google_id),  # placeholder password
            "created_at": datetime.now(timezone.utc),
        }
        result = db["users"].insert_one(user_doc)
        user_id = str(result.inserted_id)
    else:
        user_id = str(user["_id"])
        # Patch google_id if missing
        if not user.get("google_id"):
            db["users"].update_one(
                {"_id": user["_id"]}, {"$set": {"google_id": google_id}}
            )

    token = create_access_token({"user_id": user_id, "email": email, "name": name})
    return {
        "access_token": token,
        "token_type": "bearer",
        "user": {"id": user_id, "name": name, "email": email},
    }
