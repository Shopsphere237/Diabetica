from fastapi import APIRouter, Depends, HTTPException, status, UploadFile, File
from fastapi.responses import FileResponse as FastAPIFileResponse
from app.config.db import get_db
from app.utils.dependencies import get_current_user
from app.schemas.file_schema import FileResponse
from app.models.file_model import format_file_helper
from bson import ObjectId
from datetime import datetime
import os
import shutil
from app.ml.image_model_prediction import predict_image
import app.state as app_state

router = APIRouter()

UPLOAD_DIR = "uploads"

# Ensure upload directory exists
os.makedirs(UPLOAD_DIR, exist_ok=True)

MAX_FILE_SIZE = 10 * 1024 * 1024  # 10 MB

@router.post("/upload", response_model=FileResponse)
def upload_file(
    file: UploadFile = File(...),
    # current_user: dict = Depends(get_current_user),
    db=Depends(get_db)
):
    try:
        file.file.seek(0, os.SEEK_END)
        file_size = file.file.tell()
        file.file.seek(0)
        
        if file_size > MAX_FILE_SIZE:
            raise HTTPException(
                status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                detail=f"File size exceeds the limit of {MAX_FILE_SIZE // (1024 * 1024)}MB."
            )
            
        # Create a unique filename to avoid collisions
        timestamp = datetime.utcnow().strftime("%Y%m%d%H%M%S")
        unique_filename = f"{timestamp}_{file.filename}"
        file_path = os.path.join(UPLOAD_DIR, unique_filename)
        
        # Save file to disk
        with open(file_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)
        print("file path:",file_path)
        prediction = predict_image(file_path)
        file_size = os.path.getsize(file_path)

        print("\n\n\n\n RAW MODEL OUTPUT:", prediction)

        file_doc = {
            "filename": unique_filename,
            "original_name": file.filename,
            "user_id": "69ecaf30a3d4dcf779c3ed01",
            "size": file_size,
            "created_at": datetime.utcnow(),

            "ml_result": {
                "prediction": prediction.get("prediction"),
                "risk_level": prediction.get("risk_level"),
                "disease_ratio": prediction.get("disease_ratio"),
                "confidence": prediction.get("confidence"),
                "metrics": prediction.get("metrics")
            }
        }

        result = db["files"].insert_one(file_doc)
        inserted_file = db["files"].find_one({"_id": result.inserted_id})

        # Update shared state → Swagger schema auto-syncs on next /openapi.json
        app_state.last_ml_result = prediction
        app_state.last_file_context = {
            "id":            str(inserted_file["_id"]),
            "filename":      inserted_file.get("filename", ""),
            "original_name": inserted_file.get("original_name", ""),
            "user_id":       str(inserted_file.get("user_id", "")),
            "size":          inserted_file.get("size", 0),
            "created_at":    inserted_file.get("created_at", "").isoformat()
                             if hasattr(inserted_file.get("created_at"), "isoformat")
                             else str(inserted_file.get("created_at", "")),
        }

        return format_file_helper(inserted_file)
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Could not upload file: {str(e)}"
        )

@router.get("", response_model=list[FileResponse])
def list_files(
    # current_user: dict = Depends(get_current_user),
      db=Depends(get_db)):
    files_cursor = db["files"].find({
        # "user_id": current_user["id"]
        "user_id": "69ecaf30a3d4dcf779c3ed01"
        })
    return [format_file_helper(f) for f in files_cursor]

@router.delete("/{file_id}")
def delete_file(
    file_id: str,
    # current_user: dict = Depends(get_current_user),
    db=Depends(get_db)
):
    try:
        obj_id = ObjectId(file_id)
    except Exception:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid file ID format")
        
    file_doc = db["files"].find_one({
        "_id": obj_id,
        # "user_id": current_user["id"]
        "user_id": "69ecaf30a3d4dcf779c3ed01"
        })
    
    if not file_doc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="File not found")
        
    file_path = os.path.join(UPLOAD_DIR, file_doc["filename"])
    if os.path.exists(file_path):
        os.remove(file_path)
        
    db["files"].delete_one({"_id": obj_id})
    return {"message": "File deleted successfully"}

@router.get("/{file_id}/download")
def download_file(
    file_id: str,
    # current_user: dict = Depends(get_current_user),
    db=Depends(get_db)
):
    try:
        obj_id = ObjectId(file_id)
    except Exception:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid file ID format")
        
    file_doc = db["files"].find_one({
        "_id": obj_id, 
        # "user_id": current_user["id"]
        "user_id": "69ecaf30a3d4dcf779c3ed01"
        })
    
    if not file_doc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="File not found")
        
    file_path = os.path.join(UPLOAD_DIR, file_doc["filename"])
    if not os.path.exists(file_path):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="File physically not found on server")
        
    return FastAPIFileResponse(
        path=file_path, 
        filename=file_doc["original_name"], 
        media_type="application/octet-stream"
    )
