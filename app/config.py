import json, boto3
from pydantic_settings import BasicSettings


class Settings(BasicSettings):
    database_url: str = ""  
    secret_key: str = ""
    cors_origins: str = "*"
    aws_region: str = "*"
    rekognition_collection_id: str = "biometric_auth_faces"

    @property
    def cors_origins_list(self) -> list[str]:
        return [o.strip() for o in self.cors.origins.split(",")]

def get_settings()-> Settings:
    """Loading secrets from AWS Secrets Manager at runtime """
    client = boto3.client("secretsmanager", region_name="us-east-1")

    try:
        secret = client.get_secret_value(SecretId="biometric_auth/app-secrets")
        data = json.loads(secret["SecretString"])
        return Settings(**data)
    except Exception:
        return Settings()

settings = get_settings() 

     
