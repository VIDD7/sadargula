import unittest

from app.public_pages import render_home_page, render_privacy_policy_page


class TestPublicPages(unittest.TestCase):
    def test_home_page_shows_download_cta_when_apk_available(self):
        html = render_home_page(apk_available=True, apk_size_mb=48.3, app_version="1.0")
        self.assertIn("Sadar Gula", html)
        self.assertIn("#0F5247", html)
        self.assertIn("/download/sadargula.apk", html)
        self.assertIn("48,3 MB", html)
        self.assertIn('href="/privacy"', html)
        self.assertIn("/assets/logo.png", html)

    def test_home_page_without_apk_hides_broken_download_link(self):
        html = render_home_page(apk_available=False)
        self.assertIn("Sadar Gula", html)
        self.assertNotIn("/download/sadargula.apk", html)
        self.assertIn('href="/privacy"', html)

    def test_privacy_policy_covers_zero_photo_storage_and_contact(self):
        html = render_privacy_policy_page()
        self.assertIn("Kebijakan Privasi Sadar Gula", html)
        self.assertIn("tidak menyimpan foto", html.lower())
        self.assertIn("Google Sign-In", html)
        self.assertIn("davidguntoro848@gmail.com", html)


if __name__ == "__main__":
    unittest.main()
