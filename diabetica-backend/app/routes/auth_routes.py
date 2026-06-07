from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from pymongo.database import Database

from app.config.db import get_db
from app.schemas.user_schema import (
    SignupRequest, SignupResponse,
    LoginRequest, LoginResponse, UserPublic
)
from app.utils.auth import hash_password, verify_password, create_access_token

router = APIRouter()

@router.post("/signup", response_model=SignupResponse)
def signup(req: SignupRequest, db: Database = Depends(get_db)):
    # Check if user already exists
    if db["users"].find_one({"email": req.email}):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email already registered"
        )
    
    # Hash the password
    hashed_pwd = hash_password(req.password)
    
    # Create the user document
    user_doc = {
        "name": req.name,
        "email": req.email,
        "password": hashed_pwd,
        "created_at": datetime.now(timezone.utc)
    }
    
    # Insert into database
    result = db["users"].insert_one(user_doc)
    
    return SignupResponse(
        message="User created successfully",
        user_id=str(result.inserted_id)
    )

@router.post("/login", response_model=LoginResponse)
def login(req: LoginRequest, db: Database = Depends(get_db)):
    # Find user by email
    user = db["users"].find_one({"email": req.email})
    
    # Return same error for user not found or invalid password
    invalid_credentials_error = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid email or password"
    )
    
    if not user:
        raise invalid_credentials_error
        
    if not verify_password(req.password, user["password"]):
        raise invalid_credentials_error
        
    # Generate JWT token
    payload = {
        "user_id": str(user["_id"]),
        "email": user["email"],
        "name": user["name"]
    }
    access_token = create_access_token(payload)
    
    return LoginResponse(
        access_token=access_token,
        token_type="bearer",
        user=UserPublic(
            id=str(user["_id"]),
            name=user["name"],
            email=user["email"]
        )
    )
