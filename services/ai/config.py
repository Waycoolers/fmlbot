import os


class Settings:
    AI_API_KEY: str = os.getenv("AI_API_KEY", "")
    PORT: int = int(os.getenv("AI_PORT", 8083))
    INTERNAL_API_SECRET: str = os.getenv("INTERNAL_API_SECRET", "")


settings = Settings()
