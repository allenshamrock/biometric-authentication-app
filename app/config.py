import json, os, boto3
from dotenv import load_dotenv
from pydantic_settings import BaseSettings

load_dotenv("app/.env")


class Settings(BaseSettings):
    database_url: str = ""
    secret_key: str = ""
    cors_origins: str = "http://localhost:5173,http://127.0.0.1:5173"
    aws_region: str = "us-east-1"
    rekognition_collection_id: str = "biometric_auth_faces"

    model_config = {
        "env_file": "app/.env",
        "env_file_encoding": "utf-8",
        "extra": "ignore",
    }

    @property
    def cors_origins_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",")]


def get_settings() -> Settings:
    if os.environ.get("AWS_EXECUTION_ENV"):
        client = boto3.client("secretsmanager", region_name="us-east-1")
        try:
            # Read both secrets and merge them
            db_secret = client.get_secret_value(SecretId="biometric-auth/database")
            app_secret = client.get_secret_value(SecretId="biometric-auth/app")

            data = {
                **json.loads(db_secret["SecretString"]),
                **json.loads(app_secret["SecretString"]),
            }
            return Settings(**data)
        except Exception as e:
            print(f"[WARNING] Secrets Manager failed: {e}")

    return Settings()


settings = get_settings()