from pydantic import BaseModel
from typing import Optional

class Metrics(BaseModel):
    accuracy: float = 0.0
    sensitivity: float = 0.0
    specificity: float = 0.0
    precision: float = 0.0
    f1_score: float = 0.0

    class Config:
        json_schema_extra = {
            "example": {
                "accuracy": 0.8833,
                "sensitivity": 1.0,
                "specificity": 0.8017,
                "precision": 0.7790,
                "f1_score": 0.8758
            }
        }

class MLResult(BaseModel):
    prediction: str = "No Disease"
    risk_level: str = "Low"
    disease_ratio: float = 0.0
    confidence: float = 0.0
    metrics: Metrics = Metrics()

    class Config:
        json_schema_extra = {
            "example": {
                "prediction": "Diabetic Retinopathy Detected",
                "risk_level": "High",
                "disease_ratio": 0.5281,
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
