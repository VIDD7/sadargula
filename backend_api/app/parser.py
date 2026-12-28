import re
from typing import List, Optional, Tuple
from app.schemas import ExplicitIngredientSchema, ParseNutritionResponse

_WATER_PATTERN = re.compile(r"\b(air|water)\b", re.IGNORECASE)
_EXPLICIT_PCT_PATTERN = re.compile(
    r"^(.+?)\s*\(?\s*(\d+(?:[.,]\d+)?)\s*%\s*\)?\s*$"
)
_STOP_INGREDIENTS_PATTERN = re.compile(
    r"\n\s*(?:diproduksi|didistribusikan|mengandung\s+alergen|informasi\s+alergen|"
    r"baik\s+digunakan|simpan|bpom|halal|exp\b|kode\s+produksi)",
    re.IGNORECASE,
)


def _to_float(raw: str) -> float:
    return float(raw.strip().replace(",", "."))


def _extract_serving_ml(text: str) -> Optional[float]:
    # Prioritas baris yang menyebut Takaran Saji / Serving Size
    labeled = re.search(
        r"(?:takaran\s*saji|serving\s*size)[^\d]{0,30}(\d+(?:[.,]\d+)?)\s*(ml|mL|l|liter)\b",
        text,
        re.IGNORECASE,
    )
    if labeled:
        value = _to_float(labeled.group(1))
        unit = labeled.group(2).lower()
        return value * 1000.0 if unit in ("l", "liter") else value

    # Cadangan: cari angka pertama yang diikuti mL di teks
    fallback = re.search(r"(\d+(?:[.,]\d+)?)\s*ml\b", text, re.IGNORECASE)
    if fallback:
        return _to_float(fallback.group(1))
    return None


def _extract_energy_kcal(text: str) -> Optional[float]:
    # Dahulukan "Energi Total" agar tidak tertukar dengan "Energi dari Lemak"
    total_match = re.search(
        r"(?:energi\s*total|total\s*energy)[^\d]{0,30}(\d+(?:[.,]\d+)?)\s*(?:kkal|kcal)?(?!\s*%)",
        text,
        re.IGNORECASE,
    )
    if total_match:
        return _to_float(total_match.group(1))

    general_match = re.search(
        r"(?<!dari\s)\b(?:energi|energy)\b(?!\s*dari)[^\d]{0,25}(\d+(?:[.,]\d+)?)\s*(?:kkal|kcal)?(?!\s*%)",
        text,
        re.IGNORECASE,
    )
    if general_match:
        return _to_float(general_match.group(1))
    return None


def _extract_grams(pattern: str, text: str) -> Optional[float]:
    match = re.search(
        rf"(?:{pattern})[^\d]{{0,30}}(\d+(?:[.,]\d+)?)\s*(?:g|gr|gram)?(?!\s*%)",
        text,
        re.IGNORECASE,
    )
    if match:
        return _to_float(match.group(1))
    return None


def _extract_sodium_mg(text: str) -> Optional[float]:
    match = re.search(
        r"(?:natrium|sodium|garam|salt)[^\d]{0,30}(\d+(?:[.,]\d+)?)\s*(mg|g)\b",
        text,
        re.IGNORECASE,
    )
    if not match:
        return None
    value = _to_float(match.group(1))
    unit = match.group(2).lower()
    return value * 1000.0 if unit == "g" else value


def _extract_ingredients(text: str) -> List[str]:
    match = re.search(
        r"(?:komposisi|ingredients)\s*[:.]?\s*(.+)",
        text,
        re.IGNORECASE | re.DOTALL,
    )
    if not match:
        return []

    block = match.group(1)
    # Potong bagian footer kemasan jika terbawa OCR
    stop_match = _STOP_INGREDIENTS_PATTERN.search(block)
    if stop_match:
        block = block[: stop_match.start()]

    # Ratakan baris baru jadi spasi, lalu hapus titik akhir kalimat
    flattened = re.sub(r"\s+", " ", block).strip().rstrip(".")

    # Split koma yang BUKAN koma desimal (contoh aman: "0,5%")
    parts = re.split(r"(?<!\d),|,(?!\d)", flattened)
    cleaned: List[str] = []
    for part in parts:
        item = part.strip(" .;:")
        if item:
            cleaned.append(item)
    return cleaned


def _extract_explicit_ingredients(
    ingredients: List[str],
) -> List[ExplicitIngredientSchema]:
    results: List[ExplicitIngredientSchema] = []
    for raw in ingredients:
        match = _EXPLICIT_PCT_PATTERN.match(raw.strip())
        if not match:
            continue
        name = match.group(1).replace("(", "").strip()
        pct = _to_float(match.group(2))
        if name and 0 < pct <= 100:
            results.append(ExplicitIngredientSchema(name=name, pct=pct))
    return results


def _detect_water_rank(ingredients: List[str]) -> Tuple[bool, Optional[int]]:
    for idx, item in enumerate(ingredients):
        if _WATER_PATTERN.search(item):
            return True, idx + 1
    return False, None


def parse_nutrition_text(
    raw_text: str,
    drink_name: Optional[str] = None,
) -> ParseNutritionResponse:
    """Mengubah teks mentah label OCR menjadi objek terstruktur berbasis regex."""
    warnings: List[str] = []

    serving_ml = _extract_serving_ml(raw_text)
    if serving_ml is None:
        warnings.append("Takaran saji (mL) tidak terdeteksi; silakan isi manual di Preview.")

    energy_kcal = _extract_energy_kcal(raw_text)
    if energy_kcal is None:
        warnings.append("Energi (kkal) tidak terdeteksi; diisi sementara 0.")

    sugar_g = _extract_grams(r"gula(?:\s*total)?|total\s*sugars?|sugars?", raw_text)
    if sugar_g is None:
        warnings.append("Gula (g) tidak terdeteksi; diisi sementara 0.")

    sat_fat_g = _extract_grams(
        r"lemak\s*jenuh|saturated\s*fat|sat\.?\s*fat",
        raw_text,
    )
    if sat_fat_g is None:
        warnings.append("Lemak jenuh (g) tidak terdeteksi; diisi sementara 0.")

    sodium_mg = _extract_sodium_mg(raw_text)
    if sodium_mg is None:
        warnings.append("Natrium (mg) tidak terdeteksi; diisi sementara 0.")

    ingredients = _extract_ingredients(raw_text)
    if not ingredients:
        warnings.append("Daftar komposisi tidak terdeteksi.")

    explicit_items = _extract_explicit_ingredients(ingredients)
    has_water, water_rank = _detect_water_rank(ingredients)

    final_name = (drink_name or "").strip() or "Minuman Tanpa Nama"

    return ParseNutritionResponse(
        name=final_name,
        serving_size_ml=serving_ml,
        sugar_g=sugar_g or 0.0,
        energy_kcal=energy_kcal or 0.0,
        sodium_mg=sodium_mg or 0.0,
        sat_fat_g=sat_fat_g or 0.0,
        ingredients=ingredients,
        explicit_ingredients=explicit_items,
        has_water_in_ingredients=has_water,
        water_rank=water_rank,
        parser_method="regex_local",
        warnings=warnings,
    )
