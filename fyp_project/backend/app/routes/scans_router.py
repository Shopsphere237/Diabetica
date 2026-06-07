from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from pymongo.database import Database
from bson import ObjectId
from app.config.db import get_db
from app.utils.dependencies import get_current_user
from pydantic import BaseModel
from typing import Optional
from app.schemas.ml_schema import MLResult
import app.state as app_state

router = APIRouter()


class SaveScanRequest(BaseModel):
    """Called by Flutter after /api/predict returns results — saves them linked to user."""
    ml_result: MLResult
    risk_level: Optional[str] = None          # "Low" | "Moderate" | "High"
    doctor_comments: Optional[str] = None
    image_name: Optional[str] = None


class ScanResponse(BaseModel):
    id: str
    user_id: str
    scan_date: str
    ml_result: MLResult
    risk_level: str
    diagnosis_label: str
    doctor_comments: str
    image_name: str

    class Config:
        json_schema_extra = {
            "example": {
                "id": "69fec55a41d03dfc4a9313d4",
                "user_id": "69ecaf30a3d4dcf779c3ed01",
                "scan_date": "2026-05-09 05:25:46",
                "ml_result": {
                    "prediction": "Diabetic Retinopathy Detected",
                    "disease_ratio": 0.6809,
                    "confidence": 1.0,
                    "metrics": {
                        "accuracy": 0.8833,
                        "sensitivity": 1.0,
                        "specificity": 0.8017,
                        "precision": 0.7790,
                        "f1_score": 0.8758
                    }
                },
                "risk_level": "High",
                "diagnosis_label": "Diabetic Retinopathy Detected",
                "doctor_comments": "Patient shows signs of moderate DR.",
                "image_name": "14_test.tif"
            }
        }


@router.get("", response_model=dict[str, list[ScanResponse] | int])
def get_scans(
    current_user=Depends(get_current_user), db: Database = Depends(get_db)
):
    """Return all retinal scans for the current user, newest first."""
    cursor = db["retinal_scans"].find(
        {"user_id": current_user["id"]}
    ).sort("scan_date", -1).limit(50)

    scans = []
    for doc in cursor:
        doc["id"] = str(doc["_id"])
        doc["scan_date"] = str(doc.get("scan_date", ""))
        
        # Handle backward compatibility if someone still has flat documents
        if "ml_result" not in doc:
             doc["ml_result"] = {
                 "prediction": doc.get("diagnosis_label"),
                 "disease_ratio": doc.get("disease_ratio"),
                 "confidence": doc.get("confidence"),
                 "metrics": {
                     "accuracy": doc.get("accuracy"),
                     "sensitivity": doc.get("sensitivity"),
                     "specificity": doc.get("specificity"),
                     "precision": doc.get("precision"),
                     "f1_score": doc.get("f1_score"),
                 }
             }
        
        scans.append(doc)
    return {"scans": scans, "total": len(scans)}


@router.post("")
def save_scan(
    body: SaveScanRequest,
    current_user=Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Save a retinal scan result linked to the authenticated user."""
    # Extract values for derivation if needed
    ratio = body.ml_result.disease_ratio or 0.0
    
    doc = {
        "user_id": current_user["id"],
        "scan_date": datetime.now(timezone.utc),
        "ml_result": body.ml_result.dict(),
        "risk_level": body.risk_level or _derive_risk(ratio),
        "diagnosis_label": body.ml_result.prediction or _derive_label(ratio),
        "doctor_comments": body.doctor_comments or "",
        "image_name": body.image_name or "",
    }
    result = db["retinal_scans"].insert_one(doc)
    # Update shared state so Swagger ScanResponse example stays live
    app_state.last_scan_id = str(result.inserted_id)
    app_state.last_image_name = body.image_name or ""
    app_state.last_ml_result = body.ml_result.dict()
    return {"message": "Scan saved", "scan_id": str(result.inserted_id)}


@router.get("/{scan_id}", response_model=ScanResponse)
def get_scan(
    scan_id: str,
    current_user=Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Return a single scan — only if it belongs to the authenticated user."""
    try:
        oid = ObjectId(scan_id)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid scan ID")

    scan = db["retinal_scans"].find_one({"_id": oid})
    if not scan:
        raise HTTPException(status_code=404, detail="Scan not found")
    if scan["user_id"] != current_user["id"]:
        raise HTTPException(status_code=403, detail="Access denied")

    scan["id"] = str(scan["_id"])
    scan["scan_date"] = str(scan.get("scan_date", ""))
    return scan


def _derive_risk(ratio: float) -> str:
    if ratio < 0.3:
        return "Low"
    elif ratio < 0.6:
        return "Moderate"
    return "High"


def _derive_label(ratio: float) -> str:
    if ratio < 0.2:
        return "No DR"
    elif ratio < 0.4:
        return "Mild DR"
    elif ratio < 0.6:
        return "Moderate DR"
    elif ratio < 0.8:
        return "Severe DR"
    return "Proliferative DR"
