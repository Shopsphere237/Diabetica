from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from pymongo.database import Database
from app.config.db import get_db
from app.utils.dependencies import get_current_user
from pydantic import BaseModel
from typing import Optional

router = APIRouter()


class ProfileUpdate(BaseModel):
    name: Optional[str] = None
    age: Optional[str] = None
    gender: Optional[str] = None
    phone: Optional[str] = None
    address: Optional[str] = None
    emergency_contact_name: Optional[str] = None
    emergency_contact_phone: Optional[str] = None
    blood_type: Optional[str] = None


@router.get("")
def get_profile(current_user=Depends(get_current_user), db: Database = Depends(get_db)):
    """Return the authenticated user's full profile."""
    from bson import ObjectId
    user = db["users"].find_one({"_id": ObjectId(current_user["id"])})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    profile = db["user_profiles"].find_one({"user_id": current_user["id"]}) or {}

    return {
        "id": current_user["id"],
        "name": user.get("name", ""),
        "email": user.get("email", ""),
        "created_at": str(user.get("created_at", "")),
        "age": profile.get("age", ""),
        "gender": profile.get("gender", ""),
        "phone": profile.get("phone", ""),
        "address": profile.get("address", ""),
        "emergency_contact_name": profile.get("emergency_contact_name", ""),
        "emergency_contact_phone": profile.get("emergency_contact_phone", ""),
        "blood_type": profile.get("blood_type", ""),
    }


@router.put("")
def update_profile(
    body: ProfileUpdate,
    current_user=Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Create or update the authenticated user's profile."""
    from bson import ObjectId

    update_data = {k: v for k, v in body.model_dump().items() if v is not None}
    update_data["updated_at"] = datetime.now(timezone.utc)

    # Update display name in users collection if provided
    if "name" in update_data:
        db["users"].update_one(
            {"_id": ObjectId(current_user["id"])},
            {"$set": {"name": update_data["name"]}},
        )

    # Upsert user_profiles collection
    profile_fields = {k: v for k, v in update_data.items() if k != "name"}
    if profile_fields:
        profile_fields["user_id"] = current_user["id"]
        db["user_profiles"].update_one(
            {"user_id": current_user["id"]},
            {"$set": profile_fields},
            upsert=True,
        )

    return {"message": "Profile updated successfully"}
