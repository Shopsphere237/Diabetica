from pydantic import BaseModel
from datetime import datetime
from typing import Optional
from app.schemas.ml_schema import MLResult

class FileResponse(BaseModel):
    id: str
    filename: str
    original_name: str
    user_id: str
    size: int
    created_at: datetime

    ml_result: Optional[MLResult] = None

    class Config:
        json_schema_extra = {
            "example": {
                "id": "69fec55a41d03dfc4a9313d4",
                "filename": "20260509052544_14_test.tif",
                "original_name": "14_test.tif",
                "user_id": "69ecaf30a3d4dcf779c3ed01",
                "size": 770200,
                "created_at": "2026-05-09T05:25:46.205Z",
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
                }
            }
        }
