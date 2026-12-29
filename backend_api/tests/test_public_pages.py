import unittest

from app.public_pages import render_home_page, render_privacy_policy_page


class TestPublicPages(unittest.TestCase):
    def test_home_page_contains_branding_and_privacy_link(self):
        html = render_home_page()
        self.assertIn("Sadar Gula", html)
        self.assertIn("#0F5247", html)
        self.assertIn('href="/privacy"', html)
        self.assertIn("davidguntoro848@gmail.com", html)

    def test_privacy_policy_covers_zero_photo_storage_and_contact(self):
        html = render_privacy_policy_page()
        self.assertIn("Kebijakan Privasi Sadar Gula", html)
        self.assertIn("tidak menyimpan foto", html.lower())
        self.assertIn("Google Sign-In", html)
        self.assertIn("davidguntoro848@gmail.com", html)


if __name__ == "__main__":
    unittest.main()
