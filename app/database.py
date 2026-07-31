from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base
from app.config import settings

url = settings.database_url

if not url:
    raise RuntimeError(
        "\n\nDATABASE_URL is empty!\n"
        "Create app/.env with:\n"
        "  DATABASE_URL=sqlite:///./local.db\n"
    )

if url.startswith("sqlite"):
    engine = create_engine(
        url,
        connect_args={"check_same_thread": False}, 
    )
else:
    engine = create_engine(
        url,
        connect_args={"connect_timeout": 5, "sslmode": "require"}, 
        pool_pre_ping=True,
        pool_recycle=300,
    )

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()