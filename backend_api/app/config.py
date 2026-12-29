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


def _parse_int_env(name: str, default: int) -> int:
    """Membaca variabel environment bertipe integer dengan fallback aman."""
    raw = os.getenv(name, "").strip()
    if not raw:
        return default
    try:
        value = int(raw)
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

    # Konfigurasi Gmail SMTP + Firebase Admin untuk email reset kata sandi bertema SadarGula
    smtp_host: str = os.getenv("SMTP_HOST", "smtp.gmail.com").strip()
    smtp_port: int = _parse_int_env("SMTP_PORT", 465)
    smtp_user: str = os.getenv("SMTP_USER", "").strip()
    smtp_app_password: str = os.getenv("SMTP_APP_PASSWORD", "").strip()
    smtp_from_name: str = os.getenv("SMTP_FROM_NAME", "Sadar Gula").strip() or "Sadar Gula"
    firebase_service_account_path: str = os.getenv(
        "FIREBASE_SERVICE_ACCOUNT_PATH",
        "",
    ).strip()

    @property
    def is_llm_configured(self) -> bool:
        return bool(self.llm_api_key and self.llm_base_url and self.llm_model)

    @property
    def is_email_configured(self) -> bool:
        return bool(self.resend_api_key and self.resend_from_email)

    @property
    def resolved_firebase_service_account_path(self) -> Path | None:
        if not self.firebase_service_account_path:
            return None
        path = Path(self.firebase_service_account_path)
        if not path.is_absolute():
            path = _BASE_DIR / path
        return path

    @property
    def is_smtp_configured(self) -> bool:
        return bool(self.smtp_host and self.smtp_user and self.smtp_app_password)

    @property
    def is_password_reset_email_configured(self) -> bool:
        cred_path = self.resolved_firebase_service_account_path
        has_transport = self.is_email_configured or self.is_smtp_configured
        return bool(has_transport and cred_path is not None and cred_path.is_file())


settings = Settings()
