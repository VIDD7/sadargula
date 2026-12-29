import re
from typing import List, Optional
from pydantic import BaseModel, Field, field_validator

class ExplicitIngredientSchema(BaseModel):
    """Bahan yang persentasenya tertulis eksplisit di label, mis. Bubuk Kakao (2%)."""
    name: str
    pct: float


class ParseNutritionRequest(BaseModel):
    """Data yang dikirim Flutter ke POST /parse-nutrition."""
    raw_text: str = Field(
        default="",
        max_length=12000,
        description="Teks mentah gabungan hasil ML Kit OCR (fallback / full image)",
    )
    nutrition_text: Optional[str] = Field(
        default=None,
        max_length=8000,
        description="Teks OCR khusus potongan kotak nutrition_table hasil YOLO11n (opsional)",
    )
    ingredients_text: Optional[str] = Field(
        default=None,
        max_length=8000,
        description="Teks OCR khusus potongan kotak ingredients hasil YOLO11n (opsional)",
    )
    drink_name: Optional[str] = Field(
        default=None,
        max_length=120,
        description="Nama minuman opsional yang diketik pengguna sebelum scan",
    )


class ParseNutritionResponse(BaseModel):
    """Struktur JSON balasan yang siap dibaca DrinkSimulation.fromMap() di Flutter."""
    name: str
    serving_size_ml: Optional[float] = None
    sugar_g: float = 0.0
    energy_kcal: float = 0.0
    sodium_mg: float = 0.0
    sat_fat_g: float = 0.0
    ingredients: List[str] = Field(default_factory=list)
    explicit_ingredients: List[ExplicitIngredientSchema] = Field(default_factory=list)

    # Metadata tambahan untuk transparansi debugging & UI preview
    has_water_in_ingredients: bool = False
    water_rank: Optional[int] = None
    parser_method: str = "regex_local"
    warnings: List[str] = Field(default_factory=list)


class ChatHistoryItem(BaseModel):
    """Satu pesan riwayat percakapan agar AI tetap nyambung multi-giliran."""
    role: str = Field(..., pattern="^(user|assistant)$")
    text: str = Field(..., min_length=1, max_length=2000)

    @field_validator("text")
    @classmethod
    def clean_text(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Isi riwayat pesan tidak boleh kosong.")
        return cleaned


class ChatUserContext(BaseModel):
    """Konteks profil AHA pengguna yang dikirim Flutter (opsional)."""
    name: Optional[str] = None
    age: Optional[int] = Field(default=None, ge=0, le=120)
    gender: Optional[str] = Field(default=None, description="male atau female")
    aha_limit_g: Optional[float] = Field(
        default=None,
        ge=0,
        description="Batas harian AHA (gram). Kosongkan/null untuk usia < 2 tahun.",
    )
    unit_display: str = Field(default="gram", pattern="^(gram|sdt)$")
    language: str = Field(default="id", pattern="^(id|en)$")


class ChatDrinkContext(BaseModel):
    """Konteks minuman yang sedang dibuka pengguna (opsional)."""
    name: str = Field(..., min_length=1, max_length=120)
    serving_size_ml: float = Field(gt=0)
    sugar_g: float = Field(ge=0)
    energy_kcal: float = Field(default=0.0, ge=0)
    sodium_mg: float = Field(default=0.0, ge=0)
    sat_fat_g: float = Field(default=0.0, ge=0)
    ingredients: List[str] = Field(default_factory=list, max_length=50)

    @field_validator("ingredients")
    @classmethod
    def clean_ingredients(cls, value: List[str]) -> List[str]:
        return [item.strip() for item in value if item and item.strip()]


class ChatRequest(BaseModel):
    """Data yang dikirim Flutter ke POST /chat."""
    message: str = Field(..., min_length=1, max_length=1000)
    history: List[ChatHistoryItem] = Field(default_factory=list, max_length=20)
    user_context: Optional[ChatUserContext] = None
    drink_context: Optional[ChatDrinkContext] = None

    @field_validator("message")
    @classmethod
    def clean_message(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Pesan pertanyaan tidak boleh kosong.")
        return cleaned


class ChatResponse(BaseModel):
    """Balasan terstruktur dari POST /chat."""
    reply: str
    mode: str = Field(description="local_rule_based | medical_guardrail | llm_api")
    guardrail_triggered: bool = False
    disclaimer: str
    
_EMAIL_PATTERN = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$")


class SendVerificationRequest(BaseModel):
    """Data yang dikirim Flutter untuk meminta OTP 6 digit."""
    email: str = Field(..., min_length=5, max_length=254)
    language: str = Field(default="id", pattern="^(id|en)$")

    @field_validator("email")
    @classmethod
    def normalize_and_validate_email(cls, value: str) -> str:
        cleaned = value.strip().lower()
        if not _EMAIL_PATTERN.match(cleaned):
            raise ValueError("Format email tidak valid.")
        return cleaned


class SendVerificationResponse(BaseModel):
    """Konfirmasi pengiriman OTP (kode OTP sengaja tidak disertakan)."""
    email: str
    sent: bool
    mode: str = Field(description="console_mock | resend_api")
    expires_in_seconds: int
    message: str


class VerifyCodeRequest(BaseModel):
    """Data yang dikirim Flutter untuk mencocokkan OTP 6 digit."""
    email: str = Field(..., min_length=5, max_length=254)
    code: str = Field(..., min_length=6, max_length=6, pattern=r"^\d{6}$")
    language: str = Field(default="id", pattern="^(id|en)$")

    @field_validator("email")
    @classmethod
    def normalize_and_validate_email(cls, value: str) -> str:
        cleaned = value.strip().lower()
        if not _EMAIL_PATTERN.match(cleaned):
            raise ValueError("Format email tidak valid.")
        return cleaned


class VerifyCodeResponse(BaseModel):
    """Hasil pengecekan OTP (status 200 dengan flag verified agar mudah dibaca UI)."""
    email: str
    verified: bool
    message: str
    remaining_attempts: Optional[int] = None


class PasswordResetRequest(BaseModel):
    """Data yang dikirim Flutter untuk meminta email reset kata sandi bertema SadarGula."""
    email: str = Field(..., min_length=5, max_length=254)
    language: str = Field(default="id", pattern="^(id|en)$")

    @field_validator("email")
    @classmethod
    def normalize_and_validate_email(cls, value: str) -> str:
        cleaned = value.strip().lower()
        if not _EMAIL_PATTERN.match(cleaned):
            raise ValueError("Format email tidak valid.")
        return cleaned


class PasswordResetResponse(BaseModel):
    """Konfirmasi pengiriman email reset kata sandi (tautan tidak pernah dikembalikan ke client)."""
    email: str
    sent: bool
    mode: str = Field(description="resend_html | smtp_html")
    message: str

