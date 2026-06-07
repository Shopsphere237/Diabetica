"""
predict_router.py
-----------------
FastAPI route that receives a single retinal fundus image, runs the
prediction + evaluation pipeline, and returns all metrics.

All heavy lifting (preprocessing, inference, metrics) is done in
app.ml.image_model_prediction.predict_image().
"""

import os
import tempfile
import shutil

from fastapi import APIRouter, File, UploadFile, HTTPException, status
from app.ml.image_model_prediction import predict_image
from app.schemas.ml_schema import MLResult
import app.state as app_state

router = APIRouter()

ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".tiff", ".tif"}


# ── Route ─────────────────────────────────────────────────────────────────────

@router.post("/predict", response_model=dict[str, MLResult])
def predict(file: UploadFile = File(...)):
    """
    Upload ONE retinal fundus image → prediction + full evaluation metrics.

    Response fields
    ---------------
    prediction                      : "Diabetic Retinopathy Detected" | "No Disease"
    confidence                      : max pixel probability in output map  [0, 1]
    disease_ratio                   : fraction of pixels predicted positive [0, 1]
    best_threshold                  : threshold that maximised F1 (grid search 0.1–0.9)
    best_f1                         : best F1 score found during threshold search
    Area under the ROC curve        : ROC-AUC (None if only one class in pseudo-GT)
    Area under Precision-Recall curve : PR-AUC (None if only one class)
    confusion_matrix                : [[TN, FP], [FN, TP]]
    Global Accuracy                 : (TP+TN) / total
    Specificity                     : TN / (TN+FP)
    Sensitivity                     : TP / (TP+FN)
    Precision                       : TP / (TP+FP)
    Jaccard similarity score        : [jaccard_class0, jaccard_class1]
    F1 score (F-measure)            : binary F1 at threshold_confusion=0.45
    """
    tmp_path = None

    try:
        # 1. Extension check
        ext = os.path.splitext(file.filename or "")[1].lower()
        if ext not in ALLOWED_EXTENSIONS:
            raise HTTPException(
                status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
                detail=(
                    f"Unsupported file type '{ext}'. "
                    f"Allowed: {', '.join(sorted(ALLOWED_EXTENSIONS))}"
                ),
            )

        # 2. Empty file check
        file.file.seek(0, os.SEEK_END)
        file_size = file.file.tell()
        file.file.seek(0)

        if file_size == 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Uploaded file is empty.",
            )

        # 3. Save to temp file
        with tempfile.NamedTemporaryFile(delete=False, suffix=ext) as tmp:
            shutil.copyfileobj(file.file, tmp)
            tmp_path = tmp.name

        # 4. Run the full prediction + evaluation pipeline
        result = predict_image(tmp_path)

        # 5. Surface any internal error as an HTTP 500
        if "error" in result:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=result["error"],
            )

        # 6. Update shared state → Swagger schema auto-syncs on next /openapi.json
        app_state.last_ml_result = result

        return {"ml_result": result}

    except HTTPException:
        raise

    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=str(e),
        )

    finally:
        if tmp_path and os.path.exists(tmp_path):
            os.remove(tmp_path)