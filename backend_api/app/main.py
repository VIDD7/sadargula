from pathlib import Path
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, HTMLResponse
from app.chat_service import generate_chat_reply
from app.config import settings
from app.parser import parse_nutrition_text
from app.password_reset_service import (
    PasswordResetError,
    send_themed_password_reset_email,
)
from app.public_pages import render_home_page, render_privacy_policy_page
from app.schemas import (
    ChatRequest,
    ChatResponse,
    ParseNutritionRequest,
    ParseNutritionResponse,
    PasswordResetRequest,
    PasswordResetResponse,
    SendVerificationRequest,
    SendVerificationResponse,
    VerifyCodeRequest,
    VerifyCodeResponse,
)
from app.verification_service import (
    VerificationError,
    send_verification_code,
    verify_email_code,
)

_is_prod = settings.app_env.lower() == "production"
_BASE_DIR = Path(__file__).resolve().parent.parent
_LOGO_PATH = Path(__file__).resolve().parent / "static" / "sadargula_logo.png"
_APK_PATH = _BASE_DIR / "releases" / "SadarGula-v1.0.apk"

app = FastAPI(
    title="Sadar Gula API",
    description="Backend untuk ekstraksi teks label nutrisi, Tanya AI, dan verifikasi email Sadar Gula.",
    version="0.4.0",
    docs_url=None if _is_prod else "/docs",
    redoc_url=None if _is_prod else "/redoc",
    openapi_url=None if _is_prod else "/openapi.json",
)

# Izinkan akses dari aplikasi mobile & pengujian web
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/", response_class=HTMLResponse)
def read_root():
    apk_ready = _APK_PATH.is_file()
    apk_stat = _APK_PATH.stat() if apk_ready else None
    apk_size_mb = (apk_stat.st_size / (1024 * 1024)) if apk_stat else None
    apk_cache_key = str(int(apk_stat.st_mtime)) if apk_stat else None
    return HTMLResponse(
        content=render_home_page(
            apk_available=apk_ready,
            apk_size_mb=apk_size_mb,
            apk_cache_key=apk_cache_key,
        ),
        headers={"Cache-Control": "no-store, no-cache, must-revalidate"},
    )


@app.get("/privacy", response_class=HTMLResponse)
def privacy_policy():
    return HTMLResponse(content=render_privacy_policy_page())


@app.get("/assets/logo.png")
@app.get("/favicon.ico")
def serve_logo():
    if not _LOGO_PATH.is_file():
        raise HTTPException(status_code=404, detail="Logo tidak ditemukan.")
    return FileResponse(
        path=_LOGO_PATH,
        media_type="image/png",
        headers={"Cache-Control": "public, max-age=86400"},
    )


@app.get("/download/sadargula.apk")
def download_apk():
    """Mengunduh file APK Android Sadar Gula langsung dari folder releases/."""
    if not _APK_PATH.is_file():
        raise HTTPException(
            status_code=404,
            detail="File APK belum tersedia di server.",
        )
    return FileResponse(
        path=_APK_PATH,
        media_type="application/vnd.android.package-archive",
        filename="SadarGula-v1.0.apk",
        headers={"Cache-Control": "no-store, no-cache, must-revalidate"},
    )


@app.get("/health")
def health_check():
    """Endpoint cek cepat status server dan konfigurasi layanan opsional."""
    return {
        "status": "ok",
        "env": settings.app_env,
        "llm_configured": settings.is_llm_configured,
        "email_configured": settings.is_email_configured,
        "password_reset_email_configured": settings.is_password_reset_email_configured,
    }


@app.post("/parse-nutrition", response_model=ParseNutritionResponse)
def parse_nutrition(payload: ParseNutritionRequest):
    """Menerima teks OCR mentah (dan opsional teks crop YOLO) lalu mengembalikan JSON nutrisi."""
    if not (
        payload.raw_text.strip()
        or (payload.nutrition_text and payload.nutrition_text.strip())
        or (payload.ingredients_text and payload.ingredients_text.strip())
    ):
        raise HTTPException(
            status_code=422,
            detail="Minimal satu teks OCR (raw_text, nutrition_text, atau ingredients_text) harus diisi.",
        )

    return parse_nutrition_text(
        raw_text=payload.raw_text,
        nutrition_text=payload.nutrition_text,
        ingredients_text=payload.ingredients_text,
        drink_name=payload.drink_name,
    )


@app.post("/chat", response_model=ChatResponse)
def chat(payload: ChatRequest):
    """Melayani pertanyaan edukasi Tanya AI dengan batasan non-medis & konteks profil AHA."""
    return generate_chat_reply(payload)


@app.post("/auth/send-verification", response_model=SendVerificationResponse)
def auth_send_verification(payload: SendVerificationRequest):
    """Membuat dan mengirim OTP 6 digit (console_mock atau resend_api)."""
    try:
        return send_verification_code(
            email=payload.email,
            lang=payload.language,
        )
    except VerificationError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.message) from exc


@app.post("/auth/verify-code", response_model=VerifyCodeResponse)
def auth_verify_code(payload: VerifyCodeRequest):
    """Memverifikasi OTP 6 digit terhadap kode aktif di server."""
    return verify_email_code(
        email=payload.email,
        code=payload.code,
        lang=payload.language,
    )


@app.post("/auth/send-password-reset", response_model=PasswordResetResponse)
def auth_send_password_reset(payload: PasswordResetRequest):
    """Membuat link reset Firebase resmi lalu mengirim email HTML minimalis bertema SadarGula."""
    try:
        return send_themed_password_reset_email(
            email=payload.email,
            lang=payload.language,
        )
    except PasswordResetError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.message) from exc
