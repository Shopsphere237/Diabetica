# app/state.py
# Shared mutable state — updated after every successful ML prediction.
# Injected into the OpenAPI schema so Swagger always shows a live example.

last_ml_result: dict = {
    "prediction": "No Disease",
    "risk_level": "Low",
    "disease_ratio": 0.0,
    "confidence": 0.0,
    "metrics": {
        "accuracy": 0.0,
        "sensitivity": 0.0,
        "specificity": 0.0,
        "precision": 0.0,
        "f1_score": 0.0
    }
}

# File-level context for FileResponse schema example
last_file_context: dict = {}

# Scan-level context for ScanResponse schema example
last_scan_id: str = ""
last_image_name: str = ""
