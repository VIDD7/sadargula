from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from email.utils import formataddr
import logging
import smtplib
import ssl
import time
from typing import Dict

import httpx

from app.config import settings
from app.email_templates import build_password_reset_email
from app.schemas import PasswordResetResponse

logger = logging.getLogger(__name__)

# Jeda minimal antar permintaan reset ke email yang sama agar tidak spam SMTP
RESET_COOLDOWN_SECONDS = 45
_last_reset_sent_at: Dict[str, float] = {}


class PasswordResetError(Exception):
    """Error terkontrol yang diterjemahkan ke HTTPException oleh FastAPI."""

    def __init__(self, message: str, status_code: int = 400):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def _ensure_firebase_admin():
    """Inisialisasi Firebase Admin SDK secara lazy menggunakan file Service Account."""
    try:
        import firebase_admin
        from firebase_admin import auth as fb_auth, credentials
    except ImportError as exc:
        raise PasswordResetError(
            "Layanan atur ulang kata sandi sedang tidak tersedia. Coba beberapa saat lagi.",
            status_code=503,
        ) from exc

    cred_path = settings.resolved_firebase_service_account_path
    if cred_path is None or not cred_path.is_file():
        raise PasswordResetError(
            "Layanan atur ulang kata sandi sedang tidak tersedia. Coba beberapa saat lagi.",
            status_code=503,
        )

    if not firebase_admin._apps:
        cred = credentials.Certificate(str(cred_path))
        firebase_admin.initialize_app(cred)

    return fb_auth


def _generate_firebase_reset_link(email: str) -> str | None:
    """Membuat tautan reset resmi Firebase Auth. Mengembalikan None jika akun belum terdaftar."""
    fb_auth = _ensure_firebase_admin()
    try:
        return fb_auth.generate_password_reset_link(email)
    except fb_auth.UserNotFoundError:
        return None
    except Exception as exc:
        logger.warning("Gagal membuat tautan reset Firebase: %s", exc)
        raise PasswordResetError(
            "Gagal membuat tautan atur ulang kata sandi.",
            status_code=502,
        ) from exc


def _send_via_resend(
    *,
    recipient_email: str,
    subject: str,
    plain_text: str,
    html_body: str,
    lang: str,
) -> None:
    """Mengirim email HTML minimalis melalui Resend API."""
    headers = {
        "Authorization": f"Bearer {settings.resend_api_key}",
        "Content-Type": "application/json",
    }
    body = {
        "from": settings.resend_from_email,
        "to": [recipient_email],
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
    except Exception as exc:
        logger.warning("Gagal mengirim email reset via Resend: %s", exc)
        # Gunakan status 424 agar Cloudflare meneruskan pesan JSON ke aplikasi (tidak dibajak 502)
        raise PasswordResetError(
            "Gagal mengirim email atur ulang kata sandi. Coba beberapa saat lagi."
            if lang == "id"
            else "Failed to send password reset email. Please try again shortly.",
            status_code=424,
        ) from exc


def _send_via_smtp(
    *,
    recipient_email: str,
    subject: str,
    plain_text: str,
    html_body: str,
) -> None:
    """Mengirim email multipart (text/plain + text/html) via Gmail SMTP SSL/STARTTLS."""
    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = formataddr((settings.smtp_from_name, settings.smtp_user))
    msg["To"] = recipient_email

    # Urutan MIME standar: plain text dulu, baru HTML sebagai versi kaya
    msg.attach(MIMEText(plain_text, "plain", "utf-8"))
    msg.attach(MIMEText(html_body, "html", "utf-8"))

    context = ssl.create_default_context()
    try:
        if settings.smtp_port == 465:
            with smtplib.SMTP_SSL(
                settings.smtp_host,
                settings.smtp_port,
                timeout=15,
                context=context,
            ) as server:
                server.login(settings.smtp_user, settings.smtp_app_password)
                server.sendmail(settings.smtp_user, [recipient_email], msg.as_string())
        else:
            with smtplib.SMTP(
                settings.smtp_host,
                settings.smtp_port,
                timeout=15,
            ) as server:
                server.ehlo()
                server.starttls(context=context)
                server.ehlo()
                server.login(settings.smtp_user, settings.smtp_app_password)
                server.sendmail(settings.smtp_user, [recipient_email], msg.as_string())
    except smtplib.SMTPAuthenticationError as exc:
        logger.warning("Autentikasi SMTP gagal: %s", exc)
        raise PasswordResetError(
            "Gagal mengirim email atur ulang kata sandi. Coba beberapa saat lagi.",
            status_code=424,
        ) from exc
    except Exception as exc:
        logger.warning("Gagal mengirim email SMTP: %s", exc)
        raise PasswordResetError(
            "Gagal mengirim email atur ulang kata sandi. Coba beberapa saat lagi.",
            status_code=424,
        ) from exc


def send_themed_password_reset_email(
    email: str,
    lang: str = "id",
) -> PasswordResetResponse:
    """Membuat link reset Firebase resmi lalu mengirimkannya dengan template HTML SadarGula."""
    if not settings.is_password_reset_email_configured:
        raise PasswordResetError(
            "Layanan pengiriman email sedang tidak tersedia. Coba beberapa saat lagi.",
            status_code=503,
        )

    now = time.monotonic()
    last_sent = _last_reset_sent_at.get(email)
    if last_sent is not None:
        elapsed = now - last_sent
        if elapsed < RESET_COOLDOWN_SECONDS:
            wait_sec = max(1, int(RESET_COOLDOWN_SECONDS - elapsed))
            raise PasswordResetError(
                f"Tunggu {wait_sec} detik sebelum mengirim ulang email reset."
                if lang == "id"
                else f"Please wait {wait_sec} seconds before requesting another reset email.",
                status_code=429,
            )

    reset_link = _generate_firebase_reset_link(email)
    _last_reset_sent_at[email] = now

    use_resend = settings.is_email_configured
    active_mode = "resend_html" if use_resend else "smtp_html"

    # Praktik keamanan anti-account-enumeration: jangan bocorkan apakah email terdaftar atau tidak
    neutral_msg = (
        "Jika email terdaftar, tautan atur ulang kata sandi telah dikirim."
        if lang == "id"
        else "If the email is registered, a password reset link has been sent."
    )

    if reset_link is None:
        return PasswordResetResponse(
            email=email,
            sent=True,
            mode=active_mode,
            message=neutral_msg,
        )

    subject, plain_text, html_body = build_password_reset_email(
        recipient_email=email,
        reset_link=reset_link,
        lang=lang,
    )
    if use_resend:
        _send_via_resend(
            recipient_email=email,
            subject=subject,
            plain_text=plain_text,
            html_body=html_body,
            lang=lang,
        )
    else:
        _send_via_smtp(
            recipient_email=email,
            subject=subject,
            plain_text=plain_text,
            html_body=html_body,
        )

    return PasswordResetResponse(
        email=email,
        sent=True,
        mode=active_mode,
        message=neutral_msg,
    )
