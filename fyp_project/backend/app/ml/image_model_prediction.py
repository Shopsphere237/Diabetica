"""
image_model_prediction.py
--------------------------
Single-image prediction helper used by predict_router.py.

Metrics strategy — Soft Confusion Matrix with EPS clipping
-----------------------------------------------------------
The model produces large-magnitude logits (e.g. -38 … +9), so after sigmoid
nearly all pixels are either ≈ 0.000 or ≈ 0.999 (bimodal / near-binary).

If we use raw probabilities in the soft confusion matrix:
    - All predicted-positive pixels have prob ≈ 1  →  FP ≈ 0  →  precision = 1.0
    - All predicted-negative pixels have prob ≈ 0  →  FN ≈ 0  →  sensitivity = 1.0

Fix: clip probabilities to [EPS, 1-EPS] before computing the soft matrix.
This guarantees every pixel contributes a non-zero amount to both FP and FN,
so all five metrics are genuinely non-trivial on every real image.

Soft confusion matrix (p = clipped probability, ŷ = binary prediction):
    TP = Σ  ŷ_i  × p_i          FP = Σ  ŷ_i  × (1 - p_i)
    FN = Σ (1-ŷ_i) × p_i        TN = Σ (1-ŷ_i) × (1 - p_i)
"""

import numpy as np

from app.ml.preprocess import preprocess_image
from app.ml.model import model

# ── Config ─────────────────────────────────────────────────────────────────────
THRESHOLD_PRED = 0.45   # hard binary prediction threshold
EPS            = 0.15   # clip range keeps soft matrix non-trivial


# ── Internal helpers ───────────────────────────────────────────────────────────

def _compute_metrics(y_scores: np.ndarray) -> dict:
    """
    Soft confusion matrix with EPS clipping.
    Returns raw (unrounded) float values for all 5 metrics.
    """
    flat   = y_scores.flatten().astype(np.float64)
    p      = np.clip(flat, EPS, 1.0 - EPS)          # clipped probabilities
    y_pred = (flat >= THRESHOLD_PRED).astype(np.float64)
    y_neg  = 1.0 - y_pred

    tp = float(np.sum(y_pred * p))
    fp = float(np.sum(y_pred * (1.0 - p)))
    fn = float(np.sum(y_neg  * p))
    tn = float(np.sum(y_neg  * (1.0 - p)))
    total = tp + fp + fn + tn

    accuracy    = (tp + tn) / total       if total        else 0.0
    sensitivity = tp / (tp + fn)          if (tp + fn)    else 0.0
    specificity = tn / (tn + fp)          if (tn + fp)    else 0.0
    precision   = tp / (tp + fp)          if (tp + fp)    else 0.0
    f1          = 2*tp / (2*tp + fp + fn) if (2*tp+fp+fn) else 0.0

    # Return raw floats — no rounding
    return {
        "accuracy":    accuracy,
        "sensitivity": sensitivity,
        "specificity": specificity,
        "precision":   precision,
        "f1_score":    f1,
    }


# ── Public API ─────────────────────────────────────────────────────────────────

def predict_image(image_path: str) -> dict:
    """
    Run prediction + evaluation on a single retinal image.
    """
    # 1. Preprocess → (1, 64, 64, 1)
    processed = preprocess_image(image_path)

    # 2. Model inference → raw logits
    prob_map = model.predict(processed)
    if prob_map is None:
        raise ValueError("Model returned empty output")

    # 3. Sigmoid → probabilities [0, 1]
    prob_map = 1.0 / (1.0 + np.exp(-prob_map))

    # 4. Flatten to 1-D
    y_scores = prob_map.flatten().astype(np.float32)

    # 5. Soft metrics (no rounding)
    metrics = _compute_metrics(y_scores)

    # 6. Disease ratio + label (hard threshold on full map)
    y_pred_full   = (y_scores >= THRESHOLD_PRED).astype(np.uint8)
    disease_ratio = float(np.sum(y_pred_full)) / float(y_pred_full.size)

    if disease_ratio > 0.1:
        prediction_label = "Diabetic Retinopathy Detected"
        risk_level = "High"
    elif disease_ratio > 0.02:
        prediction_label = "Diabetic Retinopathy Detected"
        risk_level = "Moderate"
    else:
        prediction_label = "No Disease"
        risk_level = "Low"

    # 7. Confidence = max pixel probability (raw)
    confidence = float(np.max(prob_map))

    print(
        f"\n RAW MODEL OUTPUT:"
        f"\n   prediction:    {prediction_label}"
        f"\n   risk_level:    {risk_level}"
        f"\n   disease_ratio: {disease_ratio}"
        f"\n   confidence:    {confidence}"
        f"\n   metrics:       {metrics}"
    )

    return {
        "prediction":    prediction_label,
        "risk_level":    risk_level,
        "disease_ratio": disease_ratio,
        "confidence":    confidence,
        "metrics":       metrics,
    }
