# import os
# import numpy as np
# class MockModel:
#     def __init__(self, weight_path):
#         self.weight_path = weight_path
        
#     def predict(self, input_data):
#         # Simulate prediction, return dummy confidence over 5 mock classes
#         pred = np.random.rand(1, 5)
#         # Normalize to represent probabilities
#         return pred / pred.sum(axis=1, keepdims=True)

# model_path = os.path.join(os.path.dirname(__file__), "weight_lstm.hdf5")
# model = MockModel(model_path)

# # /ml/model.py
# import os
# import numpy as np
# from tensorflow.keras.models import load_model

# class RealModel:
#     def __init__(self, weight_path):
#         self.model = load_model(weight_path)

#     def predict(self, input_data):
#         # segmentation output (mask)
#         pred = self.model.predict(input_data)
#         return pred


# model_path = os.path.join(os.path.dirname(__file__), "ghasif_traning.keras")
# model = RealModel(model_path)



import os
import numpy as np
from tensorflow.keras.models import load_model


class RealModel:
    """
    Wraps a Keras .keras / .hdf5 model file.
    Loads once at startup; exposes a safe predict() method.
    """

    def __init__(self, weight_path: str):
        # ── 1. File validation before handing to Keras ────────────────────────
        if not os.path.exists(weight_path):
            raise FileNotFoundError(
                f"Model weights file not found: {weight_path}\n"
                f"Make sure 'ghasif_traning.keras' is placed in: "
                f"{os.path.dirname(weight_path)}"
            )

        if os.path.getsize(weight_path) == 0:
            raise ValueError(f"Model weights file is empty: {weight_path}")

        # ── 2. Load ───────────────────────────────────────────────────────────
        print(f"[RealModel] Loading model from: {weight_path}")
        try:
            self.model = load_model(weight_path, compile=False)
        except Exception as e:
            raise RuntimeError(
                f"Keras failed to load the model file.\n"
                f"Path : {weight_path}\n"
                f"Error: {e}"
            )

        print(
            f"[RealModel] Model loaded successfully. "
            f"Input shape : {self.model.input_shape}  "
            f"Output shape: {self.model.output_shape}"
        )

    # ── Inference ─────────────────────────────────────────────────────────────
    def predict(self, input_data: np.ndarray) -> np.ndarray:
        """
        Run inference and return a 2-D probability map (H, W).

        Parameters
        ----------
        input_data : np.ndarray  — expected shape (1, 64, 64, 1)

        Returns
        -------
        np.ndarray of shape (H, W), dtype float32, values in [0, 1]

        Raises
        ------
        RuntimeError  on any prediction or shape problem
        """
        try:
            # ── 1. Input sanity check ─────────────────────────────────────────
            if input_data is None:
                raise ValueError("input_data is None.")

            if not isinstance(input_data, np.ndarray):
                input_data = np.array(input_data, dtype=np.float32)

            if input_data.ndim != 4:
                raise ValueError(
                    f"Expected 4-D input (batch, H, W, C), "
                    f"got shape: {input_data.shape}"
                )

            # ── 2. Run inference ──────────────────────────────────────────────
            raw = self.model.predict(input_data, verbose=0)

            if raw is None:
                raise ValueError("model.predict() returned None.")

            # ── 3. Cast to float32 ────────────────────────────────────────────
            pred = np.array(raw, dtype=np.float32)

            # ── 4. Squeeze batch dimension ────────────────────────────────────
            pred = np.squeeze(pred)

            # After squeeze, handle every possible shape:
            #
            #   scalar (0-D) — model output was a single value
            #   1-D          — unexpected flat output
            #   2-D          — correct: (H, W)
            #   3-D          — (H, W, C): take first channel
            #   4-D          — (B, H, W, C): squeeze didn't fully work, fix it

            if pred.ndim == 0:
                raise ValueError(
                    f"Prediction squeezed to a scalar. "
                    f"Raw output shape was: {np.array(raw).shape}. "
                    f"Check that the model output matches input shape (1,64,64,1)."
                )

            if pred.ndim == 1:
                raise ValueError(
                    f"Unexpected 1-D prediction shape: {pred.shape}. "
                    f"Raw output shape was: {np.array(raw).shape}."
                )

            if pred.ndim == 3:
                # (H, W, C) → take first channel
                pred = pred[..., 0]

            if pred.ndim == 4:
                # (B, H, W, C) → take first sample, first channel
                pred = pred[0, ..., 0]

            # ── 5. Final shape check ──────────────────────────────────────────
            if pred.ndim != 2:
                raise ValueError(
                    f"Could not reduce prediction to 2-D. "
                    f"Shape after all fixes: {pred.shape}"
                )

            # ── 6. Value range check ──────────────────────────────────────────
            if not np.isfinite(pred).all():
                raise ValueError(
                    "Prediction contains NaN or Inf values. "
                    "The model weights may be corrupted."
                )

            print(
                f"[RealModel] Prediction OK — "
                f"shape: {pred.shape}, "
                f"min: {pred.min():.4f}, "
                f"max: {pred.max():.4f}"
            )

            return pred   # shape: (H, W), float32, values in [0, 1]

        except Exception as e:
            raise RuntimeError(f"Model prediction failed: {str(e)}")


# ── Load once when the module is imported ─────────────────────────────────────
# Wrapped in try/except so a missing weights file shows a clear error message
# instead of crashing the entire application at startup.

_MODEL_PATH = os.path.join(os.path.dirname(__file__), "ghasif_traning.keras")

try:
    model = RealModel(_MODEL_PATH)
except (FileNotFoundError, RuntimeError) as _e:
    import sys
    print(
        f"\n[model.py] FATAL: Could not load model weights.\n"
        f"  Expected path : {_MODEL_PATH}\n"
        f"  Error         : {_e}\n"
        f"  Fix: Place 'ghasif_traning.keras' in the same folder as model.py\n",
        file=sys.stderr,
    )
    raise   # re-raise so FastAPI / the caller knows startup failed