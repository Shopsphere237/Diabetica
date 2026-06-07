from datetime import datetime, timezone
from fastapi import APIRouter, Depends
from pymongo.database import Database
from app.config.db import get_db
from app.utils.dependencies import get_current_user
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter()


class SymptomEntry(BaseModel):
    checker_name: Optional[str] = "Diabetic Symptom Check"
    symptoms: List[str]
    severity: str                  # "Mild" | "Moderate" | "Severe"
    recommendations: Optional[str] = None
    possible_conditions: Optional[List[str]] = None


@router.get("")
def get_symptoms(
    current_user=Depends(get_current_user), db: Database = Depends(get_db)
):
    """Return all symptom checker entries for the current user."""
    cursor = db["symptom_results"].find(
        {"user_id": current_user["id"]}
    ).sort("checked_at", -1).limit(100)

    results = []
    for doc in cursor:
        doc["_id"] = str(doc["_id"])
        doc["checked_at"] = str(doc.get("checked_at", ""))
        results.append(doc)
    return {"results": results, "total": len(results)}


@router.post("")
def save_symptom(
    body: SymptomEntry,
    current_user=Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Save a symptom checker result linked to the user."""
    doc = {
        "user_id": current_user["id"],
        "checker_name": body.checker_name,
        "symptoms": body.symptoms,
        "severity": body.severity,
        "recommendations": body.recommendations or "",
        "possible_conditions": body.possible_conditions or [],
        "checked_at": datetime.now(timezone.utc),
    }
    result = db["symptom_results"].insert_one(doc)

    # Auto-create a notification for the user
    _create_notification(
        db=db,
        user_id=current_user["id"],
        ntype="symptom_alert",
        title="Symptom Check Completed",
        message=f"Severity: {body.severity}. {len(body.symptoms)} symptom(s) logged.",
    )

    return {"message": "Symptom entry saved", "id": str(result.inserted_id)}


def _create_notification(db, user_id: str, ntype: str, title: str, message: str):
    db["notifications"].insert_one({
        "user_id": user_id,
        "type": ntype,
        "title": title,
        "message": message,
        "read": False,
        "created_at": datetime.now(timezone.utc),
    })
