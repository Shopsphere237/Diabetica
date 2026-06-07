from fastapi import FastAPI
from fastapi.openapi.utils import get_openapi
from app.routes import auth_routes, file_routes, predict_router
from app.routes import (
    profile_router,
    medical_history_router,
    scans_router,
    symptoms_router,
    notifications_router,
    dashboard_router,
    forgot_password_router,
    email_verification_router,
)
from fastapi.middleware.cors import CORSMiddleware
import app.state as app_state

app = FastAPI(title="Diabetica Backend API", version="1.0.0")

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Existing routes (unchanged) ───────────────────────────────────────────
app.include_router(auth_routes.router, prefix="/api/auth", tags=["auth"])
app.include_router(file_routes.router, prefix="/api/files", tags=["files"])
app.include_router(predict_router.router, prefix="/api")

# ── New routes ────────────────────────────────────────────────────────────
app.include_router(forgot_password_router.router, prefix="/api/auth", tags=["auth"])
app.include_router(email_verification_router.router, prefix="/api/auth", tags=["auth"])
app.include_router(profile_router.router, prefix="/api/profile", tags=["profile"])
app.include_router(medical_history_router.router, prefix="/api/medical-history", tags=["medical"])
app.include_router(scans_router.router, prefix="/api/scans", tags=["scans"])
app.include_router(symptoms_router.router, prefix="/api/symptoms", tags=["symptoms"])
app.include_router(notifications_router.router, prefix="/api/notifications", tags=["notifications"])
app.include_router(dashboard_router.router, prefix="/api/dashboard", tags=["dashboard"])


# ── Dynamic OpenAPI schema — Swagger example syncs with latest real result ─
def custom_openapi():
    # Always regenerate so the example reflects the latest prediction
    schema = get_openapi(
        title=app.title,
        version=app.version,
        routes=app.routes,
    )

    live = app_state.last_ml_result
    if not live:
        return schema

    components = schema.get("components", {}).get("schemas", {})

    # 1. Patch MLResult example
    if "MLResult" in components:
        components["MLResult"]["example"] = live

    # 2. Patch Metrics example
    if "Metrics" in components and live.get("metrics"):
        components["Metrics"]["example"] = live["metrics"]

    # 3. Patch FileResponse example — use last file context if available
    if "FileResponse" in components:
        last_file = app_state.last_file_context or {}
        components["FileResponse"]["example"] = {
            "id":            last_file.get("id", "69fec55a41d03dfc4a9313d4"),
            "filename":      last_file.get("filename", "scan.tif"),
            "original_name": last_file.get("original_name", "scan.tif"),
            "user_id":       last_file.get("user_id", "69ecaf30a3d4dcf779c3ed01"),
            "size":          last_file.get("size", 0),
            "created_at":    last_file.get("created_at", "2026-05-09T05:25:46.205Z"),
            "ml_result":     live,
        }

    # 4. Patch ScanResponse example
    if "ScanResponse" in components:
        components["ScanResponse"]["example"] = {
            "id":              app_state.last_scan_id or "69fec55a41d03dfc4a9313d4",
            "user_id":         "69ecaf30a3d4dcf779c3ed01",
            "scan_date":       "2026-05-09 05:25:46",
            "ml_result":       live,
            "risk_level":      live.get("risk_level", "Low"),
            "diagnosis_label": live.get("prediction", "No Disease"),
            "doctor_comments": "",
            "image_name":      app_state.last_image_name or "scan.tif",
        }

    return schema

app.openapi = custom_openapi


@app.get("/")
def read_root():
    return {"message": "Welcome to Diabetica Backend API. Go to /docs for API documentation."}
