# import numpy as np
# from PIL import Image

# def preprocess_image(image):
#     img = Image.open(image).convert("L")  # grayscale (IMPORTANT for retina)

#     # resize to match patch model input
#     img = img.resize((64, 64))

#     img = np.array(img)

#     # normalize
#     img = img / 255.0

#     # reshape for model
#     img = np.expand_dims(img, axis=0)   # batch
#     img = np.expand_dims(img, axis=-1)  # channel

#     return img



import os
import numpy as np
from PIL import Image


# ── Constants ─────────────────────────────────────────────────────────────────
TARGET_SIZE = (64, 64)   # (width, height) — matches model input


def preprocess_image(image_path: str) -> np.ndarray:
    """
    Load a retinal fundus image and prepare it for model inference.

    Steps
    -----
    1. Validate the file exists and is non-empty
    2. Open with PIL (handles JPEG, PNG, BMP, TIFF …)
    3. Convert → RGB → Grayscale  (handles RGBA, palette, corrupted modes)
    4. Resize to 64×64 using LANCZOS (best quality for downscaling)
    5. Normalize pixel values to [0, 1]
    6. Reshape to (1, 64, 64, 1)  — batch × H × W × channel

    Returns
    -------
    np.ndarray of shape (1, 64, 64, 1), dtype float32

    Raises
    ------
    ValueError  – for every detectable preprocessing problem
    """
    try:
        # ── 1. File validation ────────────────────────────────────────────────
        if not os.path.exists(image_path):
            raise ValueError(f"File not found: {image_path}")

        if os.path.getsize(image_path) == 0:
            raise ValueError(f"File is empty: {image_path}")

        # ── 2. Load image ─────────────────────────────────────────────────────
        try:
            img = Image.open(image_path)
            img.verify()                   # catches truncated / corrupted files
        except Exception as e:
            raise ValueError(f"Cannot open image file: {e}")

        # Re-open after verify() (verify() leaves the file pointer in bad state)
        img = Image.open(image_path)

        # ── 3. Mode conversion ────────────────────────────────────────────────
        # RGB first to normalize palette / RGBA / CMYK / etc.
        # Then L (grayscale) because the retina model expects 1 channel.
        img = img.convert("RGB").convert("L")

        # ── 4. Resize ─────────────────────────────────────────────────────────
        # LANCZOS (formerly ANTIALIAS) gives the best quality when downscaling.
        img = img.resize(TARGET_SIZE, Image.LANCZOS)

        # ── 5. To NumPy ───────────────────────────────────────────────────────
        img_array = np.array(img, dtype=np.float32)   # shape: (64, 64)

        # Validate pixel range before normalization
        if img_array.max() == img_array.min():
            raise ValueError(
                "Image has uniform pixel values (all-black or all-white). "
                "The file may be corrupted or empty."
            )

        # ── 6. Normalize to [0, 1] ────────────────────────────────────────────
        img_array = img_array / 255.0

        # ── 7. Add batch + channel dims — compatible with all NumPy versions ──
        img_array = np.expand_dims(img_array, axis=0)   # (1, 64, 64)
        img_array = np.expand_dims(img_array, axis=-1)  # (1, 64, 64, 1)

        # ── 8. Final shape assertion ──────────────────────────────────────────
        expected = (1,) + TARGET_SIZE + (1,)            # (1, 64, 64, 1)
        if img_array.shape != expected:
            raise ValueError(
                f"Unexpected output shape {img_array.shape}. "
                f"Expected {expected}."
            )

        return img_array   # dtype: float32, shape: (1, 64, 64, 1)

    except ValueError:
        raise   # re-raise our own descriptive errors unchanged

    except Exception as e:
        raise ValueError(f"Image preprocessing failed: {str(e)}")