import html
from typing import Tuple


def build_password_reset_email(
    *,
    recipient_email: str,
    reset_link: str,
    lang: str = "id",
) -> Tuple[str, str, str]:
    """Membuat (subject, plain_text, html_body) untuk email reset kata sandi.

    Selaras dengan tema Sadar Gula: kanvas #F4F6F8, header solid Emerald Teal
    #0F5247, kartu putih radius 22px (#FFFFFF, border #E2E8F0), dan tombol pil #0F5247.
    """
    is_en = lang == "en"
    safe_email = html.escape(recipient_email, quote=True)
    safe_link = html.escape(reset_link, quote=True)

    if is_en:
        subject = "Reset your Sadar Gula password"
        heading = "Reset your password"
        intro = (
            f"We received a request to reset the password for your Sadar Gula account "
            f"associated with <strong>{safe_email}</strong>."
        )
        cta_label = "Reset Password"
        fallback_note = (
            "If the button does not work, copy and open this link in your browser:"
        )
        ignore_note = (
            "If you did not request a password reset, you can safely ignore this email."
        )
        tagline = "Scan the Label, See What's Really Inside!"
        plain_text = (
            "Sadar Gula\n\n"
            f"We received a request to reset the password for your Sadar Gula account ({recipient_email}).\n\n"
            f"Open this link to set a new password:\n{reset_link}\n\n"
            "If you did not request a password reset, you can safely ignore this email.\n\n"
            f"— Sadar Gula ({tagline})"
        )
    else:
        subject = "Atur ulang kata sandi Sadar Gula"
        heading = "Atur ulang kata sandi"
        intro = (
            f"Kami menerima permintaan untuk mengatur ulang kata sandi akun Sadar Gula "
            f"untuk <strong>{safe_email}</strong>."
        )
        cta_label = "Atur Ulang Kata Sandi"
        fallback_note = (
            "Jika tombol tidak berfungsi, salin dan buka tautan berikut di browser:"
        )
        ignore_note = (
            "Jika kamu tidak meminta pengaturan ulang kata sandi, abaikan email ini."
        )
        tagline = "Pindai Labelnya, Lihat Isi Sebenarnya!"
        plain_text = (
            "Sadar Gula\n\n"
            f"Kami menerima permintaan untuk mengatur ulang kata sandi akun Sadar Gula untuk {recipient_email}.\n\n"
            f"Buka tautan berikut untuk membuat kata sandi baru:\n{reset_link}\n\n"
            "Jika kamu tidak meminta pengaturan ulang kata sandi, abaikan email ini.\n\n"
            f"— Sadar Gula ({tagline})"
        )

    html_body = f"""<!DOCTYPE html>
<html lang="{'en' if is_en else 'id'}">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>{html.escape(subject)}</title>
</head>
<body style="margin:0;padding:0;background-color:#F4F6F8;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,'Plus Jakarta Sans',Helvetica,Arial,sans-serif;color:#111827;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#F4F6F8;padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:480px;background-color:#FFFFFF;border:1px solid #E2E8F0;border-radius:22px;overflow:hidden;">
          <tr>
            <td style="background-color:#0F5247;padding:22px 28px;">
              <div style="font-size:18px;font-weight:700;letter-spacing:-0.3px;color:#FFFFFF;">Sadar Gula</div>
              <div style="margin-top:3px;font-size:12px;color:#D1E7E2;">{html.escape(tagline)}</div>
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 24px 28px;">
              <h1 style="margin:0 0 12px 0;font-size:20px;line-height:28px;font-weight:700;letter-spacing:-0.3px;color:#111827;">
                {html.escape(heading)}
              </h1>
              <p style="margin:0 0 24px 0;font-size:14px;line-height:22px;color:#475569;">
                {intro}
              </p>
              <table role="presentation" cellspacing="0" cellpadding="0" border="0" style="margin:0 0 24px 0;">
                <tr>
                  <td align="center" style="border-radius:999px;background-color:#0F5247;">
                    <a href="{safe_link}" target="_blank" rel="noopener noreferrer"
                       style="display:inline-block;padding:13px 26px;font-size:14px;font-weight:600;color:#FFFFFF;text-decoration:none;border-radius:999px;">
                      {html.escape(cta_label)}
                    </a>
                  </td>
                </tr>
              </table>
              <p style="margin:0 0 8px 0;font-size:12px;line-height:18px;color:#64748B;">
                {html.escape(fallback_note)}
              </p>
              <p style="margin:0 0 20px 0;padding:12px 14px;background-color:#F8FAFC;border:1px solid #E2E8F0;border-radius:12px;font-size:12px;line-height:18px;word-break:break-all;color:#334155;">
                <a href="{safe_link}" target="_blank" rel="noopener noreferrer" style="color:#0F5247;text-decoration:underline;">{safe_link}</a>
              </p>
              <p style="margin:0;font-size:12px;line-height:18px;color:#64748B;">
                {html.escape(ignore_note)}
              </p>
            </td>
          </tr>
        </table>
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:480px;">
          <tr>
            <td align="center" style="padding:18px 12px 0 12px;font-size:12px;line-height:18px;color:#94A3B8;">
              Sadar Gula &middot; {html.escape(tagline)}
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
"""
    return subject, plain_text, html_body


def build_verification_otp_email(
    *,
    code: str,
    expires_minutes: int = 5,
    lang: str = "id",
) -> Tuple[str, str, str]:
    """Membuat (subject, plain_text, html_body) untuk email kode verifikasi 6 digit."""
    is_en = lang == "en"
    safe_code = html.escape(code, quote=True)

    if is_en:
        subject = "Sadar Gula Email Verification Code"
        heading = "Verify your email"
        intro = "Enter the 6-digit verification code below to confirm your Sadar Gula account:"
        expiry_note = f"This code expires in {expires_minutes} minutes."
        ignore_note = "If you did not request this code, you can safely ignore this email."
        tagline = "Scan the Label, See What's Really Inside!"
        plain_text = (
            "Sadar Gula\n\n"
            f"Your Sadar Gula verification code is: {code}\n\n"
            f"This code expires in {expires_minutes} minutes. "
            "If you did not request it, you can ignore this email.\n\n"
            f"— Sadar Gula ({tagline})"
        )
    else:
        subject = "Kode Verifikasi Email Sadar Gula"
        heading = "Verifikasi email kamu"
        intro = "Masukkan 6 digit kode verifikasi berikut untuk mengonfirmasi akun Sadar Gula kamu:"
        expiry_note = f"Kode ini berlaku selama {expires_minutes} menit."
        ignore_note = "Jika kamu tidak meminta kode ini, abaikan email ini."
        tagline = "Pindai Labelnya, Lihat Isi Sebenarnya!"
        plain_text = (
            "Sadar Gula\n\n"
            f"Kode verifikasi email Sadar Gula kamu adalah: {code}\n\n"
            f"Kode ini berlaku selama {expires_minutes} menit. "
            "Abaikan email ini jika kamu tidak memintanya.\n\n"
            f"— Sadar Gula ({tagline})"
        )

    html_body = f"""<!DOCTYPE html>
<html lang="{'en' if is_en else 'id'}">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>{html.escape(subject)}</title>
</head>
<body style="margin:0;padding:0;background-color:#F4F6F8;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,'Plus Jakarta Sans',Helvetica,Arial,sans-serif;color:#111827;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#F4F6F8;padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:480px;background-color:#FFFFFF;border:1px solid #E2E8F0;border-radius:22px;overflow:hidden;">
          <tr>
            <td style="background-color:#0F5247;padding:22px 28px;">
              <div style="font-size:18px;font-weight:700;letter-spacing:-0.3px;color:#FFFFFF;">Sadar Gula</div>
              <div style="margin-top:3px;font-size:12px;color:#D1E7E2;">{html.escape(tagline)}</div>
            </td>
          </tr>
          <tr>
            <td style="padding:28px 28px 24px 28px;">
              <h1 style="margin:0 0 12px 0;font-size:20px;line-height:28px;font-weight:700;letter-spacing:-0.3px;color:#111827;">
                {html.escape(heading)}
              </h1>
              <p style="margin:0 0 20px 0;font-size:14px;line-height:22px;color:#475569;">
                {html.escape(intro)}
              </p>
              <div style="margin:0 0 20px 0;padding:18px 16px;background-color:#E6F0EE;border:1px solid #B7D4CE;border-radius:16px;text-align:center;">
                <span style="font-family:ui-monospace,SFMono-Regular,Menlo,Monaco,Consolas,monospace;font-size:30px;font-weight:700;letter-spacing:8px;color:#0F5247;">{safe_code}</span>
              </div>
              <p style="margin:0 0 8px 0;font-size:13px;line-height:20px;color:#475569;">
                {html.escape(expiry_note)}
              </p>
              <p style="margin:0;font-size:12px;line-height:18px;color:#64748B;">
                {html.escape(ignore_note)}
              </p>
            </td>
          </tr>
        </table>
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:480px;">
          <tr>
            <td align="center" style="padding:18px 12px 0 12px;font-size:12px;line-height:18px;color:#94A3B8;">
              Sadar Gula &middot; {html.escape(tagline)}
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
"""
    return subject, plain_text, html_body
