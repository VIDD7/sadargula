import unittest
from unittest.mock import patch
from app.parser import _extract_json_object, parse_nutrition_text


class NutritionParserTests(unittest.TestCase):
    """Pengujian akurasi parser memakai contoh teks nyata label minuman kemasan Indonesia."""

    def test_teh_pucuk_bilingual_bpom_label(self):
        ocr_text = """
        INFORMASI NILAI GIZI / NUTRITION FACTS
        Takaran Saji/Serving Size: 240 ml
        1,5 Sajian per Kemasan/Serving per Container
        JUMLAH PER SAJIAN/AMOUNT PER SERVING
        Energi Total/Total Energy 70 kkal/kcal
        Energi dari Lemak/Energy from Fat 0 kkal/kcal
        Lemak Total/Total Fat 0 g 0%
        Lemak Jenuh/Saturated Fat 0 g 0%
        Protein/Protein 0 g 0%
        Karbohidrat Total/Total Carbohydrate 18 g 5%
        Gula/Sugar 18 g
        Garam (Natrium)/Salt (Sodium) 10 mg 1%
        """
        result = parse_nutrition_text(
            raw_text=ocr_text, drink_name="Teh Pucuk Harum", use_llm=False
        )
        self.assertEqual(result.serving_size_ml, 240.0)
        self.assertEqual(result.energy_kcal, 70.0)
        self.assertEqual(result.sugar_g, 18.0)
        self.assertEqual(result.sat_fat_g, 0.0)
        self.assertEqual(result.sodium_mg, 10.0)

    def test_frisian_flag_serving_size_with_pack_number(self):
        """Pola 'Takaran saji 1 pak (225 ml)' harus mengambil 225, bukan gagal di angka 1."""
        ocr_text = """
        INFORMASI NILAI GIZI
        Takaran saji 1 pak (225 ml)
        Jumlah Sajian per Kemasan : 1
        JUMLAH PER SAJIAN
        Energi Total 160 kkal Energi dari Lemak 45 kkal
        Lemak Total 5 g 8%
        Lemak Jenuh 3 g 16%
        Karbohidrat Total 24 g 7%
        Gula 19 g
        Sukrosa 13 g
        Natrium 125 mg 8%
        """
        result = parse_nutrition_text(
            nutrition_text=ocr_text, drink_name="Frisian Flag UHT", use_llm=False
        )
        self.assertEqual(result.serving_size_ml, 225.0)
        self.assertEqual(result.energy_kcal, 160.0)
        self.assertEqual(result.sugar_g, 19.0)
        self.assertEqual(result.sat_fat_g, 3.0)
        self.assertEqual(result.sodium_mg, 125.0)
        self.assertEqual(result.parser_method, "yolo_crop_regex")

    def test_kapal_api_ingredients_above_nutrition_does_not_leak_sugar_pct(self):
        """Komposisi di atas tabel gizi (Gula Aren 5%) tidak boleh tertukar jadi gula 5 g."""
        ocr_text = """
        Komposisi : Air, Gula Aren (5%), Gula, Kopi Instan (1,2%), Perisa Sintetik Kopi.
        Ingredients : Water, Palm Sugar (5%), Sugar, Instant Coffee (1,2%), Synthetic Coffee Flavor.
        INFORMASI NILAI GIZI / NUTRITION FACTS
        Takaran Saji / Serving Size : 200 ml
        Energi Total / Total Energy 100 kkal
        Lemak Jenuh / Saturated Fat 0,5 g 4%
        Gula / Sugar 19 g
        Natrium / Sodium 10 mg 1%
        """
        result = parse_nutrition_text(
            raw_text=ocr_text, drink_name="Kapal Api", use_llm=False
        )
        self.assertEqual(result.serving_size_ml, 200.0)
        self.assertEqual(result.sugar_g, 19.0)
        self.assertEqual(result.sat_fat_g, 0.5)
        self.assertEqual(result.sodium_mg, 10.0)
        self.assertTrue(result.has_water_in_ingredients)
        self.assertEqual(result.water_rank, 1)
        explicit_names = {item.name: item.pct for item in result.explicit_ingredients}
        self.assertAlmostEqual(explicit_names.get("Kopi Instan", 0.0), 1.2)
        self.assertFalse(any("Water" in ing for ing in result.ingredients))

    def test_aqua_zero_sugar_and_ocr_unit_typo(self):
        """Gula Total 0 g dan typo OCR '330 m1' / '0 Kka1' tetap terbaca akurat."""
        ocr_text = """
        INFORMASI NILAI GIZI
        Takaran Saji: 330 m1
        Energi Total 0 Kka1
        Lemak Jenuh 0 g 0%
        Gula Total 0 g
        Garam (Natrium) 5 mg 0%
        """
        result = parse_nutrition_text(
            raw_text=ocr_text, drink_name="Air Mineral", use_llm=False
        )
        self.assertEqual(result.serving_size_ml, 330.0)
        self.assertEqual(result.energy_kcal, 0.0)
        self.assertEqual(result.sugar_g, 0.0)
        self.assertEqual(result.sodium_mg, 5.0)

    def test_teh_kotak_reconstructed_two_column_label(self):
        """Label 2 kolom (kotak merah Teh Kotak) setelah rekonstruksi baris spasial OCR."""
        ocr_text = """
        Takaran Saji 200ml/Serving Size 200ml
        1.5 Sajian per Kemasan/ 1.5 Servings per Package
        JUMLAH PER SAJIAN/AMOUNT PER SERVING
        Energi Total 60 kkal
        Calories 60 kcal
        Energi dari Lemak 0 kkal
        Lemak Total/Total Fat 0g 0%
        Lemak Jenuh/Saturated Fat 0g 0%
        Protein/ Protein 0g 0%
        Karbohidrat Total/Total Carbohydrate 15g 5%
        Gula/ Sugars 15g
        Garam(Natrium)/ Salt(Sodium) 25mg 2%
        """
        result = parse_nutrition_text(
            nutrition_text=ocr_text, drink_name="Teh Kotak", use_llm=False
        )
        self.assertEqual(result.serving_size_ml, 200.0)
        self.assertEqual(result.energy_kcal, 60.0)
        self.assertEqual(result.sat_fat_g, 0.0)
        self.assertEqual(result.sugar_g, 15.0)
        self.assertEqual(result.sodium_mg, 25.0)

    def test_hybrid_llm_recovers_scrambled_columns_and_extracts_json(self):
        """Mode Hybrid LLM mampu memulihkan teks OCR 2 kolom yang terpisah vertikal."""
        self.assertEqual(
            _extract_json_object('```json\n{"sugar_g": 15}\n```'),
            {"sugar_g": 15},
        )
        scrambled_ocr = "Takaran Saji 200ml\nEnergi Total\nGula/ Sugars\nNatrium\n60 kkal\n15g\n25mg"
        mock_llm_output = {
            "serving_size_ml": 200,
            "sugar_g": 15,
            "energy_kcal": 60,
            "sodium_mg": 25,
            "sat_fat_g": 0,
            "ingredients": ["Air", "Gula", "Ekstrak Teh Melati"],
        }
        with patch("app.parser.settings.llm_api_key", "dummy"), patch(
            "app.parser.settings.llm_base_url", "https://example.com"
        ), patch("app.parser.settings.llm_model", "dummy-model"), patch(
            "app.parser._parse_with_llm", return_value=mock_llm_output
        ):
            result = parse_nutrition_text(
                nutrition_text=scrambled_ocr, drink_name="Teh Kotak"
            )
        self.assertEqual(result.parser_method, "yolo_hybrid_llm")
        self.assertEqual(result.sugar_g, 15.0)
        self.assertEqual(result.energy_kcal, 60.0)
        self.assertEqual(result.sodium_mg, 25.0)
        self.assertTrue(result.has_water_in_ingredients)


    def test_solid_food_sukro_triggers_domain_warning(self):
        """Kemasan makanan padat (takaran saji gram, bukan mL) harus memberi peringatan domain."""
        ocr_text = """
        INFORMASI NILAI GIZI
        Takaran Saji: 20 g
        Energi Total 110 kkal
        Lemak Jenuh 2 g
        Gula 2 g
        Garam (Natrium) 140 mg
        """
        result = parse_nutrition_text(
            nutrition_text=ocr_text, drink_name="Kacang Sukro", use_llm=False
        )
        self.assertIsNone(result.serving_size_ml)
        self.assertTrue(any("makanan padat" in w.lower() for w in result.warnings))


if __name__ == "__main__":
    unittest.main()
