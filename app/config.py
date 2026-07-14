import json, boto3
from pydantic_settings import BasicSettings


class Settings(BasicSettings):
    database_url: str = ""  
    secret_key: str = ""
    cors_origins: str = "*"
    aws_region: str = "*"
    rekognition_collection_id: str = "biometric_auth_faces"
     
