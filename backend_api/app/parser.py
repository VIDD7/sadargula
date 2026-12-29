import re
from typing import List, Optional, Tuple
from app.schemas import ExplicitIngredientSchema, ParseNutritionResponse

_WATER_PATTERN = re.compile(r"\b(air|water)\b", re.IGNORECASE)
_EXPLICIT_PCT_PATTERN = re.compile(
    r"^(.+?)\s*\(?\s*(\d+(?:[.,]\d+)?)\s*%\s*\)?\s*$"
)
_NUTRITION_HEADER_PATTERN = re.compile(
    r"(?:informasi\s+nilai\s+gizi|nutrition\s+facts|jumlah\s+per\s+sajian)",
    re.IGNORECASE,
)
_INGREDIENTS_HEADER_PATTERN = re.compile(
    r"\b(?:komposisi|ingredients)\s*[:.]?",
    re.IGNORECASE,
)
_STOP_INGREDIENTS_PATTERN = re.compile(
    r"(?:\n\s*|\.\s+)(?:diproduksi|didistribusikan|mengandung\s+alergen|informasi\s+alergen|"
    r"contains?\s+allergens?|baik\s+digunakan|simpan|hindari\s+sinar|bpom|halal|exp\b|"
    r"kode\s+produksi|informasi\s+nilai\s+gizi|nutrition\s+facts|ingredients\s*[:.])",
    re.IGNORECASE,
)


def _to_float(raw: str) -> float:
    return float(raw.strip().replace(",", "."))


def _normalize_ocr_text(text: str) -> str:
    """Merapikan karakter umum yang sering meleset saat pembacaan OCR label kemasan."""
    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    # Perbaiki kesalahan OCR umum pada satuan (mis. "m1" -> "ml", "kka1" -> "kkal")
    normalized = re.sub(r"(\d)\s*m[1lI]\b", r"\1 ml", normalized, flags=re.IGNORECASE)
    normalized = re.sub(r"(\d)\s*kka[1lI]\b", r"\1 kkal", normalized, flags=re.IGNORECASE)
    return normalized


def _isolate_nutrition_block(raw_text: str) -> str:
    """Memisahkan area tabel gizi dari blok Komposisi agar angka persen bahan tidak tertukar."""
    text = raw_text
    header_match = _NUTRITION_HEADER_PATTERN.search(text)
    if header_match:
        text = text[header_match.start() :]

    # Potong bagian Komposisi jika muncul setelah tabel gizi
    ing_match = _INGREDIENTS_HEADER_PATTERN.search(text)
    if ing_match:
        text = text[: ing_match.start()]

    return text


def _extract_serving_ml(text: str) -> Optional[float]:
    # Prioritas baris Takaran Saji / Serving Size (mendukung pola "1 pak (225 ml)" atau "240 ml")
    labeled = re.search(
        r"(?:takaran\s*saji|serving\s*size)[^\n]{0,45}?(\d+(?:[.,]\d+)?)\s*(ml|l|liter)\b",
        text,
        re.IGNORECASE,
    )
    if labeled:
        value = _to_float(labeled.group(1))
        unit = labeled.group(2).lower()
        return value * 1000.0 if unit in ("l", "liter") else value

    # Cadangan: cari angka pertama diikuti mL di area tabel gizi
    fallback = re.search(r"(\d+(?:[.,]\d+)?)\s*ml\b", text, re.IGNORECASE)
    if fallback:
        return _to_float(fallback.group(1))
    return None


def _extract_energy_kcal(text: str) -> Optional[float]:
    # Dahulukan "Energi Total" agar tidak tertukar dengan "Energi dari Lemak"
    total_match = re.search(
        r"(?:energi\s*total|total\s*energy)[^\d\n]{0,35}(\d+(?:[.,]\d+)?)\s*(?:kkal|kcal)?(?!\s*%)",
        text,
        re.IGNORECASE,
    )
    if total_match:
        return _to_float(total_match.group(1))

    general_match = re.search(
        r"(?<!dari\s)\b(?:energi|energy)\b(?!\s*dari)[^\d\n]{0,25}(\d+(?:[.,]\d+)?)\s*(?:kkal|kcal)?(?!\s*%)",
        text,
        re.IGNORECASE,
    )
    if general_match:
        return _to_float(general_match.group(1))
    return None


def _extract_grams(pattern: str, text: str) -> Optional[float]:
    match = re.search(
        rf"\b(?:{pattern})\b[^\d]{{0,35}}(\d+(?:[.,]\d+)?)\s*(?:g|gr|gram)\b(?!\s*%)",
        text,
        re.IGNORECASE,
    )
    if match:
        return _to_float(match.group(1))

    # Cadangan jika huruf 'g' terputus atau hilang oleh OCR (tetap tolak angka %)
    loose = re.search(
        rf"\b(?:{pattern})\b[^\d\n]{{0,25}}(\d+(?:[.,]\d+)?)(?!\s*%)",
        text,
        re.IGNORECASE,
    )
    if loose:
        return _to_float(loose.group(1))
    return None


def _extract_sodium_mg(text: str) -> Optional[float]:
    match = re.search(
        r"(?:garam\s*\(\s*natrium\s*\)|natrium|sodium|garam|salt)[^\d]{0,45}(\d+(?:[.,]\d+)?)\s*(mg|g)\b",
        text,
        re.IGNORECASE,
    )
    if not match:
        return None
    value = _to_float(match.group(1))
    unit = match.group(2).lower()
    return value * 1000.0 if unit == "g" else value


def _extract_ingredients(text: str, allow_headerless: bool = False) -> List[str]:
    header_match = re.search(
        r"(?:komposisi|ingredients)\s*[:.]?\s*(.+)",
        text,
        re.IGNORECASE | re.DOTALL,
    )
    if header_match:
        block = header_match.group(1)
    elif allow_headerless and text.strip():
        # Khusus hasil crop kotak `ingredients` dari YOLO bila kata "Komposisi:" sedikit terpotong
        block = text.strip()
    else:
        return []

    # Potong bagian footer kemasan atau duplikat bahasa Inggris setelah Komposisi ID
    stop_match = _STOP_INGREDIENTS_PATTERN.search(block)
    if stop_match:
        block = block[: stop_match.start()]

    flattened = re.sub(r"\s+", " ", block).strip().rstrip(".")

    # Split koma yang BUKAN koma desimal (contoh aman: "1,2%" atau "0,5%")
    parts = re.split(r"(?<!\d),|,(?!\d)", flattened)
    cleaned: List[str] = []
    for part in parts:
        item = part.strip(" .;:-")
        if item and len(item) <= 80:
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
    raw_text: str = "",
    drink_name: Optional[str] = None,
    nutrition_text: Optional[str] = None,
    ingredients_text: Optional[str] = None,
) -> ParseNutritionResponse:
    """Mengubah teks OCR label menjadi objek terstruktur (mendukung crop terpisah YOLO + fallback)."""
    warnings: List[str] = []

    clean_raw = _normalize_ocr_text(raw_text or "")
    clean_nutr = _normalize_ocr_text(nutrition_text or "")
    clean_ing = _normalize_ocr_text(ingredients_text or "")

    # Pilih sumber teks terbaik untuk angka gizi (prioritas crop khusus nutrition_table)
    nutrition_source = clean_nutr.strip() or _isolate_nutrition_block(clean_raw)
    used_yolo_crop = bool(clean_nutr.strip() or clean_ing.strip())

    serving_ml = _extract_serving_ml(nutrition_source)
    if serving_ml is None and clean_raw and nutrition_source != clean_raw:
        serving_ml = _extract_serving_ml(clean_raw)
    if serving_ml is None:
        warnings.append("Takaran saji (mL) tidak terdeteksi; silakan isi manual di Preview.")

    energy_kcal = _extract_energy_kcal(nutrition_source)
    if energy_kcal is None:
        warnings.append("Energi (kkal) tidak terdeteksi; diisi sementara 0.")

    sugar_g = _extract_grams(
        r"gula(?:\s*total)?(?:\s*/\s*sugars?)?(?:\s*\(\s*sugars?\s*\))?|total\s*sugars?|sugars?",
        nutrition_source,
    )
    if sugar_g is None:
        warnings.append("Gula (g) tidak terdeteksi; diisi sementara 0.")

    sat_fat_g = _extract_grams(
        r"lemak\s*jenuh(?:\s*/\s*saturated\s*fat)?(?:\s*\(\s*saturated\s*fat\s*\))?|saturated\s*fat|sat\.?\s*fat",
        nutrition_source,
    )
    if sat_fat_g is None:
        warnings.append("Lemak jenuh (g) tidak terdeteksi; diisi sementara 0.")

    sodium_mg = _extract_sodium_mg(nutrition_source)
    if sodium_mg is None:
        warnings.append("Natrium (mg) tidak terdeteksi; diisi sementara 0.")

    # Ekstrak komposisi: utamakan crop `ingredients`, fallback ke raw_text gabungan
    ingredients = (
        _extract_ingredients(clean_ing, allow_headerless=True)
        if clean_ing.strip()
        else []
    )
    if not ingredients and clean_raw:
        ingredients = _extract_ingredients(clean_raw, allow_headerless=False)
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
        parser_method="yolo_crop_regex" if used_yolo_crop else "regex_local",
        warnings=warnings,
    )
