from fastapi import APIRouter, Depends
from pymongo.database import Database
from bson import ObjectId
from app.config.db import get_db
from app.utils.dependencies import get_current_user

router = APIRouter()


@router.get("")
def get_notifications(
    current_user=Depends(get_current_user), db: Database = Depends(get_db)
):
    """Return all notifications for the current user, newest first."""
    cursor = db["notifications"].find(
        {"user_id": current_user["id"]}
    ).sort("created_at", -1).limit(50)

    items = []
    for doc in cursor:
        doc["_id"] = str(doc["_id"])
        doc["created_at"] = str(doc.get("created_at", ""))
        items.append(doc)

    unread = sum(1 for n in items if not n.get("read", False))
    return {"notifications": items, "unread_count": unread}


@router.put("/{notification_id}/read")
def mark_read(
    notification_id: str,
    current_user=Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Mark a single notification as read (only if owned by user)."""
    result = db["notifications"].update_one(
        {"_id": ObjectId(notification_id), "user_id": current_user["id"]},
        {"$set": {"read": True}},
    )
    if result.matched_count == 0:
        return {"message": "Notification not found or access denied"}
    return {"message": "Marked as read"}


@router.put("/read-all")
def mark_all_read(
    current_user=Depends(get_current_user), db: Database = Depends(get_db)
):
    """Mark all of the user's notifications as read."""
    db["notifications"].update_many(
        {"user_id": current_user["id"]},
        {"$set": {"read": True}},
    )
    return {"message": "All notifications marked as read"}
