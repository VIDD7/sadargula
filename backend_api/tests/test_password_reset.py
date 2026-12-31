import unittest
from unittest.mock import patch

from app import password_reset_service
from app.email_templates import (
    build_password_reset_email,
    build_verification_otp_email,
)


class TestEmailTemplates(unittest.TestCase):
    def test_indonesian_template_matches_sadargula_theme_and_escapes_html(self):
        subject, plain, html_body = build_password_reset_email(
            recipient_email='user+<script>@example.com',
            reset_link='https://sadargula-58840.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=abc',
            lang='id',
        )

        self.assertEqual(subject, 'Atur ulang kata sandi Sadar Gula')
        self.assertIn('Sadar Gula', html_body)
        self.assertIn('#F4F6F8', html_body)
        self.assertIn('#0F5247', html_body)
        self.assertIn('border-radius:22px', html_body)
        self.assertIn('Atur Ulang Kata Sandi', html_body)
        # Pastikan tidak ada XSS/raw script tag yang lolos ke HTML
        self.assertNotIn('<script>', html_body)
        self.assertIn('&lt;script&gt;', html_body)
        self.assertIn('https://sadargula-58840.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=abc', plain)

    def test_english_template_renders_cleanly(self):
        subject, plain, html_body = build_password_reset_email(
            recipient_email='demo@example.com',
            reset_link='https://example.com/reset?token=123',
            lang='en',
        )
        self.assertEqual(subject, 'Reset your Sadar Gula password')
        self.assertIn('Reset Password', html_body)
        self.assertIn('Scan the Label', html_body)
        self.assertIn('demo@example.com', plain)


    def test_otp_template_matches_sadargula_theme(self):
        subject, plain, html_body = build_verification_otp_email(
            code='482910',
            expires_minutes=5,
            lang='id',
        )
        self.assertEqual(subject, 'Kode Verifikasi Email Sadar Gula')
        self.assertIn('482910', html_body)
        self.assertIn('#F4F6F8', html_body)
        self.assertIn('#0F5247', html_body)
        self.assertIn('#E6F0EE', html_body)
        self.assertIn('border-radius:22px', html_body)
        self.assertIn('482910', plain)


class TestPasswordResetService(unittest.TestCase):
    def setUp(self):
        password_reset_service._last_reset_sent_at.clear()

    def test_raises_503_when_not_configured(self):
        with patch.object(
            type(password_reset_service.settings),
            'is_password_reset_email_configured',
            new=property(lambda self: False),
        ):
            with self.assertRaises(password_reset_service.PasswordResetError) as ctx:
                password_reset_service.send_themed_password_reset_email('uji@example.com', 'id')
            self.assertEqual(ctx.exception.status_code, 503)

    def test_sends_themed_email_via_resend_when_resend_configured(self):
        sent_calls = []

        def fake_resend(**kwargs):
            sent_calls.append(kwargs)

        with patch.object(
            type(password_reset_service.settings),
            'is_password_reset_email_configured',
            new=property(lambda self: True),
        ), patch.object(
            type(password_reset_service.settings),
            'is_email_configured',
            new=property(lambda self: True),
        ), patch.object(
            password_reset_service,
            '_generate_firebase_reset_link',
            return_value='https://sadargula-58840.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=xyz',
        ), patch.object(
            password_reset_service,
            '_send_via_resend',
            side_effect=fake_resend,
        ):
            res = password_reset_service.send_themed_password_reset_email('uji@example.com', 'id')
            self.assertTrue(res.sent)
            self.assertEqual(res.mode, 'resend_html')
            self.assertEqual(len(sent_calls), 1)
            self.assertEqual(sent_calls[0]['recipient_email'], 'uji@example.com')
            self.assertIn('Atur Ulang Kata Sandi', sent_calls[0]['html_body'])

            # Permintaan ulang langsung dalam masa cooldown harus ditolak (429)
            with self.assertRaises(password_reset_service.PasswordResetError) as ctx:
                password_reset_service.send_themed_password_reset_email('uji@example.com', 'id')
            self.assertEqual(ctx.exception.status_code, 429)

    def test_sends_themed_email_via_smtp_fallback(self):
        sent_calls = []

        def fake_smtp(**kwargs):
            sent_calls.append(kwargs)

        with patch.object(
            type(password_reset_service.settings),
            'is_password_reset_email_configured',
            new=property(lambda self: True),
        ), patch.object(
            type(password_reset_service.settings),
            'is_email_configured',
            new=property(lambda self: False),
        ), patch.object(
            password_reset_service,
            '_generate_firebase_reset_link',
            return_value='https://sadargula-58840.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=xyz',
        ), patch.object(
            password_reset_service,
            '_send_via_smtp',
            side_effect=fake_smtp,
        ):
            res = password_reset_service.send_themed_password_reset_email('smtp@example.com', 'id')
            self.assertTrue(res.sent)
            self.assertEqual(res.mode, 'smtp_html')
            self.assertEqual(len(sent_calls), 1)

    def test_anti_enumeration_when_user_not_found(self):
        with patch.object(
            type(password_reset_service.settings),
            'is_password_reset_email_configured',
            new=property(lambda self: True),
        ), patch.object(
            password_reset_service,
            '_generate_firebase_reset_link',
            return_value=None,
        ), patch.object(
            password_reset_service,
            '_send_via_smtp',
        ) as mock_smtp:
            res = password_reset_service.send_themed_password_reset_email('tidakada@example.com', 'id')
            self.assertTrue(res.sent)
            mock_smtp.assert_not_called()


if __name__ == '__main__':
    unittest.main()
