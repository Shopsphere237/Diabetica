from fastapi import APIRouter, Depends
from pymongo.database import Database
from bson import ObjectId
from app.config.db import get_db
from app.utils.dependencies import get_current_user

router = APIRouter()


@router.get("")
def get_dashboard(
    current_user=Depends(get_current_user), db: Database = Depends(get_db)
):
    """Return aggregated dashboard data for the current user."""
    uid = current_user["id"]

    # User info
    user = db["users"].find_one({"_id": ObjectId(uid)})
    profile = db["user_profiles"].find_one({"user_id": uid}) or {}

    # Latest scan
    latest_scan_doc = db["retinal_scans"].find_one(
        {"user_id": uid}, sort=[("scan_date", -1)]
    )
    latest_scan = None
    if latest_scan_doc:
        ml_res = latest_scan_doc.get("ml_result")
        if not ml_res:
            ml_res = {
                "prediction": latest_scan_doc.get("diagnosis_label", "Unknown"),
                "disease_ratio": latest_scan_doc.get("disease_ratio", 0),
                "confidence": latest_scan_doc.get("confidence", 0),
                "metrics": {
                    "accuracy": latest_scan_doc.get("accuracy", 0),
                    "sensitivity": latest_scan_doc.get("sensitivity", 0),
                    "specificity": latest_scan_doc.get("specificity", 0),
                    "precision": latest_scan_doc.get("precision", 0),
                    "f1_score": latest_scan_doc.get("f1_score", 0),
                }
            }
        latest_scan = {
            "id": str(latest_scan_doc["_id"]),
            "scan_date": str(latest_scan_doc.get("scan_date", "")),
            "risk_level": latest_scan_doc.get("risk_level", "Unknown"),
            "ml_result": ml_res
        }

    # Scan stats
    total_scans = db["retinal_scans"].count_documents({"user_id": uid})

    # Recent scans (last 3)
    recent_scans = []
    for doc in db["retinal_scans"].find({"user_id": uid}).sort("scan_date", -1).limit(3):
        ml_res = doc.get("ml_result")
        if not ml_res:
            ml_res = {
                "prediction": doc.get("diagnosis_label", "Unknown"),
                "disease_ratio": doc.get("disease_ratio", 0),
                "confidence": doc.get("confidence", 0),
                "metrics": {
                    "accuracy": doc.get("accuracy", 0),
                    "sensitivity": doc.get("sensitivity", 0),
                    "specificity": doc.get("specificity", 0),
                    "precision": doc.get("precision", 0),
                    "f1_score": doc.get("f1_score", 0),
                }
            }
        recent_scans.append({
            "id": str(doc["_id"]),
            "scan_date": str(doc.get("scan_date", "")),
            "risk_level": doc.get("risk_level", "Unknown"),
            "ml_result": ml_res
        })

    # Unread notifications
    unread_notifications = db["notifications"].count_documents(
        {"user_id": uid, "read": False}
    )

    # Latest symptom check
    latest_symptom = db["symptom_results"].find_one(
        {"user_id": uid}, sort=[("checked_at", -1)]
    )
    symptom_summary = None
    if latest_symptom:
        symptom_summary = {
            "severity": latest_symptom.get("severity", ""),
            "symptoms_count": len(latest_symptom.get("symptoms", [])),
            "checked_at": str(latest_symptom.get("checked_at", "")),
        }

    # Medical history summary
    med_history = db["medical_history"].find_one({"user_id": uid}) or {}

    return {
        "user": {
            "name": user.get("name", "") if user else "",
            "email": user.get("email", "") if user else "",
            "blood_type": profile.get("blood_type", ""),
            "gender": profile.get("gender", ""),
        },
        "stats": {
            "total_scans": total_scans,
            "unread_notifications": unread_notifications,
            "latest_scan": latest_scan,
        },
        "recent_scans": recent_scans,
        "latest_symptom": symptom_summary,
        "medical_summary": {
            "conditions_count": len(med_history.get("conditions", [])),
            "medications_count": len(med_history.get("medications", [])),
            "diabetes_type": med_history.get("diabetes_type", ""),
        },
    }
