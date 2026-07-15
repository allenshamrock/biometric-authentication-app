from datetime import datetime,timedelta,timezone
from passlib.context import CryptContext
from jose import jwt,JWTError
from app.config import settings

pwd_context = CryptContext(schemes=['bcrypt'], deprecated="auto")


def hashed_password(password:str)->str:
    return pwd_context.hash(password)

def verify_password(plain_password:str, hashed_password:str)->bool:
    return pwd_context.verify(plain_password,hashed_password)

def create_access_token(data:dict, expires_minutes:int = 60)->str:
    payload = data.copy()
    payload["exp"] = datetime.now(timezone.utc) + timedelta(minutes=expires_minutes)
    return jwt.encode(payload, settings.secret_key, algorithms="HS256")

def decode_token(token:str)->dict:
    try:
        return jwt.decode(token, settings.secret_key,algorithms=["HS256"])
    except JWTError:
        raise ValueError("Invalid or expired token")