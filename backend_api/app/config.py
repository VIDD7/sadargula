import os
from pathlib import Path
from dotenv import load_dotenv

# Muat file .env dari folder backend_api/ agar tetap terbaca dari direktori kerja mana pun
_BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(_BASE_DIR / ".env")


def _parse_float_env(name: str, default: float) -> float:
    """Membaca variabel environment bertipe float dengan nilai fallback yang aman."""
    raw = os.getenv(name, "").strip()
    if not raw:
        return default
    try:
        value = float(raw)
        return value if value > 0 else default
    except ValueError:
        return default


class Settings:
    app_env: str = os.getenv("APP_ENV", "development")

    # Konfigurasi LLM untuk layanan Tanya AI
    llm_api_key: str = os.getenv("LLM_API_KEY", "").strip()
    llm_base_url: str = os.getenv("LLM_BASE_URL", "").strip().rstrip("/")
    llm_model: str = os.getenv("LLM_MODEL", "").strip()
    llm_timeout_seconds: float = _parse_float_env("LLM_TIMEOUT_SECONDS", 22.0)

    # Konfigurasi Email / Resend untuk verifikasi OTP registrasi
    resend_api_key: str = os.getenv("RESEND_API_KEY", "").strip()
    resend_from_email: str = os.getenv("RESEND_FROM_EMAIL", "").strip()

    @property
    def is_llm_configured(self) -> bool:
        return bool(self.llm_api_key and self.llm_base_url and self.llm_model)

    @property
    def is_email_configured(self) -> bool:
        return bool(self.resend_api_key and self.resend_from_email)


settings = Settings()
