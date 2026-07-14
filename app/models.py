from sqlalchemy import Column,Integer,String,DateTime,ForeignKey,Boolean
from sqlalchemy.sql import func
from app.database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    email = Column(String, unique=True, index=True, nullable=False)
    hashed_password = Column(String, nullable=False)
    is_active = Column(Boolean, default=True)
    face_enrolled = Column(Boolean, default=False)
    created_at =Column(DateTime(timezone=True), server_default=func.now())


class FaceEnrollment(Base):
    __tablename__ ="face_enrollments"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"),nullable=False)
    rekognition_face_id = Column(String, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
