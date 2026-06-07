---
title: Diabetica Backend
emoji: 👁️
colorFrom: blue
colorTo: indigo
sdk: docker
app_port: 7860
pinned: false
---

# Diabetica Backend

FastAPI service: retinal-scan TensorFlow prediction + password-reset OTP.
Auth and app data live in Firebase (Auth + Firestore). This service only handles
the ML `/api/predict` endpoint and the email OTP flow.

## Required Space secrets (Settings → Variables and secrets)
- `MONGO_URI` — MongoDB Atlas connection string (stores OTP codes only)
- `DB_NAME` — e.g. `antigravity_db`
- `SECRET_KEY` — JWT signing secret
- `SMTP_EMAIL` / `SMTP_PASSWORD` — Gmail + App Password for OTP emails
- `FIREBASE_ADMIN_JSON` — full Firebase service-account JSON (paste contents)
