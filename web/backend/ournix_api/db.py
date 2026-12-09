from __future__ import annotations

import os
from collections.abc import Generator

from sqlalchemy import create_engine, text
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

DEFAULT_DATABASE_URL = "postgresql+psycopg://ournix@127.0.0.1:5433/ournix"


class Base(DeclarativeBase):
    pass


def get_database_url() -> str:
    return os.environ.get("OURNIX_DATABASE_URL", DEFAULT_DATABASE_URL)


def create_db_engine(url: str | None = None):
    return create_engine(url or get_database_url(), pool_pre_ping=True)


engine = create_db_engine()
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)


def init_db(target_engine=None) -> None:
    # Ensure ORM models are imported before metadata.create_all
    from ournix_api import models  # noqa: F401

    eng = target_engine or engine
    Base.metadata.create_all(bind=eng)
    if eng.dialect.name == "postgresql":
        with eng.begin() as conn:
            conn.execute(
                text("ALTER TABLE art_packs ADD COLUMN IF NOT EXISTS wm VARCHAR(64)")
            )
            conn.execute(
                text("ALTER TABLE art_packs ADD COLUMN IF NOT EXISTS shell VARCHAR(64)")
            )
            conn.execute(
                text("ALTER TABLE art_packs ADD COLUMN IF NOT EXISTS theme_id VARCHAR(64)")
            )
            conn.execute(
                text("ALTER TABLE art_packs ADD COLUMN IF NOT EXISTS tier1_theme_id VARCHAR(64)")
            )


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
