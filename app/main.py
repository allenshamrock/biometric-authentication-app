from fastapi import FastAPI,Depends,HTTPException,Header
from fastapi.middleware.cors import CORSMiddleware
from mangum import Mangum 
from pydantic import BaseModel,EmailStr
from sqlalchemy.orm import Session
import json

from app.config import settings 
from app.database import get_db,Base,engine
from app.models import User,FaceEnrollment
from app.utils.auth import hashed_password,verify_password,create_access_token,decode_token
from app.utils.rekognition_service import RekognitionService
app = FastAPI(title="Biometric Auth API")


app.add_middleware(
        CORSMiddleware,
        allow_origins=["http://localhost:5173","http://127.0.0.1:5173"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"]
)

rekognition=RekognitionService(
    collection_id = settings.rekognition_collection_id,
    region=settings.aws_region
)

class SignupRequest(BaseModel):
    email: EmailStr
    password: str

class LoginRequest(BaseModel):
    email: EmailStr
    password: str

class FaceEnrollmentRequest(BaseModel):
    image_base64: str

class FaceLoginRequest(BaseModel):
    image_base64:str

def get_current_user(authorization: str = Header(...), db:Session = Depends(get_db))-> User:
    try:
        token = authorization.replace("Bearer ","")
        payload = decode_token(token)
        user = db.query(User).filter(User.id == int(payload["sub"])).first()
        if not user:
            raise HTTPException(status_code=401, detail="User not found")
        return user
    except ValueError:
        raise HTTPException(status_code=401, detail="Invalid or expired token")

@app.get("/health")
def health_check():
    return {"status": "ok"}

@app.post("/auth/signup")
def signup(body:SignupRequest, db:Session = Depends(get_db)):
    if db.query(User).filter(User.email == body.email).first():
        raise HTTPException(status_code=400, detail="Email already registered")
    user = User(email=body.email, hashed_password=hashed_password(body.password))
    db.add(user)
    db.commit()
    db.refresh(user)
    token = create_access_token({"sub": str(user.id)})
    return {"access_token": token, "token_type":"bearer"}

@app.post("/auth/login")
def login(body:LoginRequest, db:Session = Depends(get_db)):
    user = db.query(User).filter(User.email == body.email).first()
    if not user or not verify_password(body.password, user.hashed_password):
        raise HTTPException(status_code=401, detail="Invalid email or password")
    token = create_access_token({"sub": str(user.id)})
    return {"access_token":token, "token_type": "bearer", "face_enrolled": user.face_enrolled}

@app.post("/auth/biometric/enroll")
def enroll_face(body:FaceEnrollmentRequest, current_user:User = Depends(get_current_user), db:Session = Depends(get_db)):
    rekognition.ensure_collection_exists()
    face_id = rekognition.enroll_face(body.image_base64, external_id=str(current_user.id))
    enrollment = FaceEnrollment(user_id=current_user.id, rekognition_face_id=face_id)
    db.add(enrollment)
    current_user.face_enrolled = True
    db.commit()
    return {"message ":"Face enrolled successfully", "face_id ":face_id}

@app.post("/auth/biometric/login")
def biometric_login(body:FaceLoginRequest, db:Session = Depends(get_db)):
    match = rekognition.search_face(body.image_base64)
    if not match:
        raise HTTPException(status_code=401, detail="Face not recognized.Please use password login")
    user = db.query(User).filter(User.id == int(match["external_id"])).first()
    if not user:
        raise HTTPException(status_code=401, detail="User not found")
    token = create_access_token({"sub":str(user.id)})
    return{
        "access_token":token,
        "token_type":"bearer",
        "confidence":match["confidence"],
        "email":user.email
    }

@app.get("/users/profile")
def get_profile(current_user:User = Depends(get_current_user)):
    return {
        "id": current_user.id,
        "email": current_user.email,
        "face_enrolled":current_user.face_enrolled,
        "created_at": current_user.created_at
    }

# Lambda entry point for AWS Lambda deployment
handler = Mangum(app, lifespan="off")

# Support migration via direct Lambda invocation
def lambda_handler(event, context):
    if event.get("action") == 'migrate':
        Base.metadata.create_all(bind=engine)
        return {"success":True, "message":"Migration complete"}
    return handler(event,context) 
    