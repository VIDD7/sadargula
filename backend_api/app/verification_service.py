from dataclasses import dataclass
import hmac
import logging
import secrets
import time
from typing import Dict
import httpx
from app.config import settings
from app.email_templates import build_verification_otp_email
from app.schemas import SendVerificationResponse, VerifyCodeResponse

logger = logging.getLogger(__name__)

CODE_TTL_SECONDS = 300        # Masa berlaku OTP: 5 menit
RESEND_COOLDOWN_SECONDS = 30  # Jeda minimal antar pengiriman ulang
MAX_ATTEMPTS = 5              # Batas salah masukkan kode sebelum hangus


class VerificationError(Exception):
    """Error terkontrol yang diterjemahkan menjadi HTTPException di main.py."""

    def __init__(self, message: str, status_code: int = 400):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


@dataclass
class _OtpRecord:
    code: str
    expires_at: float
    last_sent_at: float
    attempts: int = 0


# Penyimpanan sementara di RAM (reset otomatis saat server restart/reload)
_otp_store: Dict[str, _OtpRecord] = {}


def _prune_expired(now: float) -> None:
    expired_keys = [
        email for email, record in _otp_store.items() if now > record.expires_at
    ]
    for email in expired_keys:
        _otp_store.pop(email, None)


def _send_via_resend(email: str, code: str, lang: str) -> None:
    subject, plain_text, html_body = build_verification_otp_email(
        code=code,
        expires_minutes=CODE_TTL_SECONDS // 60,
        lang=lang,
    )

    headers = {
        "Authorization": f"Bearer {settings.resend_api_key}",
        "Content-Type": "application/json",
    }
    body = {
        "from": settings.resend_from_email,
        "to": [email],
        "subject": subject,
        "text": plain_text,
        "html": html_body,
    }

    try:
        with httpx.Client(timeout=15.0) as client:
            response = client.post(
                "https://api.resend.com/emails",
                headers=headers,
                json=body,
            )
            response.raise_for_status()
    except httpx.HTTPStatusError as exc:
        body_snippet = (exc.response.text or "")[:300]
        logger.warning(
            "Resend gagal mengirim verifikasi ke %s (HTTP %s): %s",
            email,
            exc.response.status_code,
            body_snippet,
        )
        # Gunakan status 424 agar Cloudflare tidak mengganti JSON kita dengan halaman 502 bawaan
        raise VerificationError(
            "Gagal mengirim kode verifikasi ke email ini. Coba lagi nanti atau masuk dengan Google."
            if lang == "id"
            else "Failed to send verification code to this email. Try again later or sign in with Google.",
            status_code=424,
        ) from exc
    except Exception as exc:
        logger.warning("Resend exception saat kirim verifikasi: %s", exc)
        raise VerificationError(
            "Gagal mengirim kode verifikasi. Coba beberapa saat lagi."
            if lang == "id"
            else "Failed to send verification code. Please try again shortly.",
            status_code=424,
        ) from exc


def send_verification_code(email: str, lang: str = "id") -> SendVerificationResponse:
    now = time.monotonic()
    _prune_expired(now)

    existing = _otp_store.get(email)
    if existing is not None:
        elapsed = now - existing.last_sent_at
        if elapsed < RESEND_COOLDOWN_SECONDS:
            wait_sec = max(1, int(RESEND_COOLDOWN_SECONDS - elapsed))
            raise VerificationError(
                f"Tunggu {wait_sec} detik sebelum meminta kode baru."
                if lang == "id"
                else f"Please wait {wait_sec} seconds before requesting a new code.",
                status_code=429,
            )

    code = f"{secrets.randbelow(1_000_000):06d}"

    if settings.is_email_configured:
        _send_via_resend(email, code, lang)
        mode = "resend_api"
        msg = (
            f"Kode verifikasi dikirim ke {email}."
            if lang == "id"
            else f"Verification code sent to {email}."
        )
    else:
        mode = "console_mock"
        print(
            f"\n[DEV OTP] Email: {email} | Kode: {code} | Berlaku {CODE_TTL_SECONDS // 60} menit\n",
            flush=True,
        )
        msg = (
            "Layanan pengiriman email sedang tidak tersedia. Coba beberapa saat lagi."
            if lang == "id"
            else "Email delivery is currently unavailable. Please try again later."
        )

    _otp_store[email] = _OtpRecord(
        code=code,
        expires_at=now + CODE_TTL_SECONDS,
        last_sent_at=now,
        attempts=0,
    )

    return SendVerificationResponse(
        email=email,
        sent=True,
        mode=mode,
        expires_in_seconds=CODE_TTL_SECONDS,
        message=msg,
    )


def verify_email_code(email: str, code: str, lang: str = "id") -> VerifyCodeResponse:
    now = time.monotonic()
    record = _otp_store.get(email)

    if record is None:
        return VerifyCodeResponse(
            email=email,
            verified=False,
            message=(
                "Kode belum pernah dikirim atau sudah digunakan. Silakan kirim kode baru."
                if lang == "id"
                else "No active code found or it was already used. Please request a new code."
            ),
            remaining_attempts=None,
        )

    if now > record.expires_at:
        _otp_store.pop(email, None)
        return VerifyCodeResponse(
            email=email,
            verified=False,
            message=(
                "Kode sudah kedaluwarsa. Silakan kirim ulang kode baru."
                if lang == "id"
                else "Code has expired. Please request a new one."
            ),
            remaining_attempts=0,
        )

    if record.attempts >= MAX_ATTEMPTS:
        _otp_store.pop(email, None)
        return VerifyCodeResponse(
            email=email,
            verified=False,
            message=(
                "Batas percobaan habis. Silakan kirim kode baru."
                if lang == "id"
                else "Maximum attempts reached. Please request a new code."
            ),
            remaining_attempts=0,
        )

    # Perbandingan constant-time agar lebih aman dari timing attack
    if not hmac.compare_digest(record.code, code):
        record.attempts += 1
        remaining = max(0, MAX_ATTEMPTS - record.attempts)
        if remaining == 0:
            _otp_store.pop(email, None)
            msg = (
                "Kode salah dan batas percobaan habis. Silakan kirim kode baru."
                if lang == "id"
                else "Invalid code and maximum attempts reached. Please request a new code."
            )
        else:
            msg = (
                f"Kode tidak cocok. Sisa percobaan: {remaining}."
                if lang == "id"
                else f"Invalid code. Remaining attempts: {remaining}."
            )
        return VerifyCodeResponse(
            email=email,
            verified=False,
            message=msg,
            remaining_attempts=remaining,
        )

    # Hapus kode setelah sukses agar tidak bisa dipakai ulang
    _otp_store.pop(email, None)
    return VerifyCodeResponse(
        email=email,
        verified=True,
        message=(
            "Email berhasil diverifikasi."
            if lang == "id"
            else "Email verified successfully."
        ),
        remaining_attempts=None,
    )
