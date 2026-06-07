from datetime import datetime, timezone
from fastapi import APIRouter, Depends
from pymongo.database import Database
from app.config.db import get_db
from app.utils.dependencies import get_current_user
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()


class MedicalHistoryUpdate(BaseModel):
    conditions: Optional[List[str]] = None
    medications: Optional[List[str]] = None
    allergies: Optional[List[str]] = None
    past_diagnoses: Optional[List[str]] = None
    doctor_notes: Optional[str] = None
    diabetes_type: Optional[str] = None
    diagnosis_year: Optional[str] = None


@router.get("")
def get_medical_history(
    current_user=Depends(get_current_user), db: Database = Depends(get_db)
):
    """Return the user's medical history record."""
    record = db["medical_history"].find_one({"user_id": current_user["id"]})
    if not record:
        return {
            "user_id": current_user["id"],
            "conditions": [],
            "medications": [],
            "allergies": [],
            "past_diagnoses": [],
            "doctor_notes": "",
            "diabetes_type": "",
            "diagnosis_year": "",
        }
    record["_id"] = str(record["_id"])
    return record


@router.put("")
def update_medical_history(
    body: MedicalHistoryUpdate,
    current_user=Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Create or update the user's medical history."""
    update_data = {k: v for k, v in body.model_dump().items() if v is not None}
    update_data["user_id"] = current_user["id"]
    update_data["updated_at"] = datetime.now(timezone.utc)

    db["medical_history"].update_one(
        {"user_id": current_user["id"]},
        {"$set": update_data},
        upsert=True,
    )
    return {"message": "Medical history updated"}
