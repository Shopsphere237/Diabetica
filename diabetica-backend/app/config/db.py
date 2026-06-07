import os

import certifi
from dotenv import load_dotenv
from pymongo import MongoClient, ASCENDING
from pymongo.database import Database

load_dotenv()

MONGO_URI: str = os.getenv("MONGO_URI", "mongodb://localhost:27017")
DB_NAME: str = os.getenv("DB_NAME", "antigravity_db")

# Use certifi's CA bundle so TLS to MongoDB Atlas works on slim/cloud images
# (avoids "SSL handshake failed: TLSV1_ALERT_INTERNAL_ERROR").
_client_kwargs = {"serverSelectionTimeoutMS": 20000}
if MONGO_URI.startswith("mongodb+srv") or "mongodb.net" in MONGO_URI:
    _client_kwargs["tlsCAFile"] = certifi.where()

_client = MongoClient(MONGO_URI, **_client_kwargs)
_db: Database = _client[DB_NAME]

# Ensure email uniqueness at the database level. Wrapped so the app (and the
# /api/predict model endpoint) still boots even if Mongo is briefly unreachable.
try:
    _db["users"].create_index([("email", ASCENDING)], unique=True)
except Exception as e:  # pragma: no cover
    print(f"[WARN] Mongo not reachable at startup: {e}")


def get_db() -> Database:
    """FastAPI dependency — returns the active database instance."""
    return _db
