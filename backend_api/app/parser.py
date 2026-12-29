import json
import logging
import re
from typing import Any, Dict, List, Optional, Tuple
import httpx
from app.config import settings
from app.schemas import ExplicitIngredientSchema, ParseNutritionResponse

logger = logging.getLogger(__name__)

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


def _safe_non_negative_float(value: Any) -> Optional[float]:
    if value is None or isinstance(value, bool):
        return None
    try:
        parsed = float(str(value).strip().replace(",", "."))
        return parsed if parsed >= 0 else None
    except ValueError:
        return None


def _normalize_ocr_text(text: str) -> str:
    """Merapikan karakter umum yang sering meleset saat pembacaan OCR label kemasan."""
    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    normalized = re.sub(r"(\d)\s*m[1lI]\b", r"\1 ml", normalized, flags=re.IGNORECASE)
    normalized = re.sub(r"(\d)\s*kka[1lI]\b", r"\1 kkal", normalized, flags=re.IGNORECASE)
    return normalized


def _isolate_nutrition_block(raw_text: str) -> str:
    """Memisahkan area tabel gizi dari blok Komposisi agar angka persen bahan tidak tertukar."""
    text = raw_text
    header_match = _NUTRITION_HEADER_PATTERN.search(text)
    if header_match:
        text = text[header_match.start() :]

    ing_match = _INGREDIENTS_HEADER_PATTERN.search(text)
    if ing_match:
        text = text[: ing_match.start()]

    return text


def _detect_solid_food_serving(text: str) -> bool:
    """Mendeteksi takaran saji bersatuan gram (ciri kemasan makanan padat seperti snack/biskuit)."""
    return bool(
        re.search(
            r"(?:takaran\s*saji|serving\s*size)[^\n]{0,40}?\d+(?:[.,]\d+)?\s*(?:g|gr|gram)\b",
            text,
            re.IGNORECASE,
        )
    )


def _extract_serving_ml(text: str) -> Optional[float]:
    labeled = re.search(
        r"(?:takaran\s*saji|serving\s*size)[^\n]{0,45}?(\d+(?:[.,]\d+)?)\s*(ml|l|liter)\b",
        text,
        re.IGNORECASE,
    )
    if labeled:
        value = _to_float(labeled.group(1))
        unit = labeled.group(2).lower()
        return value * 1000.0 if unit in ("l", "liter") else value

    fallback = re.search(r"(\d+(?:[.,]\d+)?)\s*ml\b", text, re.IGNORECASE)
    if fallback:
        return _to_float(fallback.group(1))
    return None


def _extract_energy_kcal(text: str) -> Optional[float]:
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
        block = text.strip()
    else:
        return []

    stop_match = _STOP_INGREDIENTS_PATTERN.search(block)
    if stop_match:
        block = block[: stop_match.start()]

    flattened = re.sub(r"\s+", " ", block).strip().rstrip(".")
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


def _extract_json_object(text: str) -> Optional[Dict[str, Any]]:
    """Mengambil objek JSON bersih dari balasan LLM (meski terbungkus markdown ```json)."""
    cleaned = text.strip()
    cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned, flags=re.IGNORECASE)
    cleaned = re.sub(r"\s*```$", "", cleaned)

    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start == -1 or end == -1 or end <= start:
        return None

    try:
        parsed = json.loads(cleaned[start : end + 1])
        return parsed if isinstance(parsed, dict) else None
    except json.JSONDecodeError:
        return None


def _extract_interactions_text(data: Dict[str, Any]) -> Optional[str]:
    steps = data.get("steps")
    if not isinstance(steps, list):
        return None
    chunks: List[str] = []
    for step in steps:
        if not isinstance(step, dict) or step.get("type") != "model_output":
            continue
        content = step.get("content")
        if not isinstance(content, list):
            continue
        for part in content:
            if isinstance(part, dict) and part.get("type") == "text":
                text = part.get("text")
                if isinstance(text, str) and text.strip():
                    chunks.append(text.strip())
    return "\n".join(chunks) if chunks else None


def _parse_with_llm(
    raw_text: str,
    nutrition_text: str,
    ingredients_text: str,
) -> Optional[Dict[str, Any]]:
    """Ekstraksi JSON terstruktur via LLM untuk menangani tabel OCR 2 kolom dan typo karakter."""
    if not settings.is_llm_configured:
        return None

    sections: List[str] = []
    if nutrition_text.strip():
        sections.append(f"[TEKS_TABEL_GIZI_YOLO]\n{nutrition_text.strip()}")
    if ingredients_text.strip():
        sections.append(f"[TEKS_KOMPOSISI_YOLO]\n{ingredients_text.strip()}")
    if raw_text.strip():
        sections.append(f"[TEKS_OCR_PENUH]\n{raw_text.strip()}")

    ocr_bundle = "\n\n".join(sections)
    prompt = (
        "Tugas: Ekstrak data Informasi Nilai Gizi dan Komposisi dari teks OCR label minuman kemasan Indonesia.\n"
        "Aturan ketat:\n"
        "1. Kembalikan HANYA 1 objek JSON valid tanpa teks tambahan.\n"
        "2. Jangan mengarang angka! Jika suatu nilai benar-benar tidak ada di teks OCR, isi null (atau [] untuk ingredients).\n"
        "3. Pada teks OCR tabel 2 kolom yang terpisah (kolom nama gizi di atas, kolom angka di bawah), pasangkan secara teliti berdasarkan urutan standar BPOM (Energi Total, Lemak Total, Lemak Jenuh, Protein, Karbohidrat Total, Gula, Garam/Natrium).\n"
        "4. Perbaiki typo OCR yang jelas hanya pada satuan/angka (mis. '159' pada baris Gula berarti 15 g jika konteksnya gram, '25mq' berarti 25 mg, '200m1' berarti 200 mL).\n"
        "5. Gunakan nilai per sajian (BUKAN angka % AKG). Untuk ingredients, gunakan daftar bahasa Indonesia saja tanpa duplikat bahasa Inggris.\n"
        "Format JSON wajib:\n"
        '{"serving_size_ml": number|null, "sugar_g": number|null, "energy_kcal": number|null, '
        '"sodium_mg": number|null, "sat_fat_g": number|null, "ingredients": [string]}\n\n'
        f"{ocr_bundle}"
    )

    base_url = settings.llm_base_url.rstrip("/")
    is_interactions = base_url.lower().endswith("/interactions")
    timeout = httpx.Timeout(min(settings.llm_timeout_seconds, 14.0), connect=6.0)

    if is_interactions:
        url = base_url
        headers = {
            "x-goog-api-key": settings.llm_api_key,
            "Content-Type": "application/json",
        }
        body: Dict[str, Any] = {
            "model": settings.llm_model,
            "input": prompt,
        }
    else:
        url = f"{base_url}/chat/completions"
        headers = {
            "Authorization": f"Bearer {settings.llm_api_key}",
            "Content-Type": "application/json",
        }
        body = {
            "model": settings.llm_model,
            "messages": [{"role": "user", "content": prompt}],
            "temperature": 0.0,
        }

    try:
        with httpx.Client(timeout=timeout) as client:
            response = client.post(url, headers=headers, json=body)
            response.raise_for_status()
            data = response.json()

        raw_reply = (
            _extract_interactions_text(data)
            if is_interactions
            else str(data["choices"][0]["message"]["content"])
        )
        if not raw_reply:
            return None
        return _extract_json_object(raw_reply)
    except Exception as exc:
        logger.warning("Hybrid LLM parser fallback ke regex (%s): %s", type(exc).__name__, exc)
        return None


def parse_nutrition_text(
    raw_text: str = "",
    drink_name: Optional[str] = None,
    nutrition_text: Optional[str] = None,
    ingredients_text: Optional[str] = None,
    use_llm: bool = True,
) -> ParseNutritionResponse:
    """Mengubah teks OCR label menjadi JSON nutrisi (Hybrid LLM terstruktur + fallback Regex)."""
    clean_raw = _normalize_ocr_text(raw_text or "")
    clean_nutr = _normalize_ocr_text(nutrition_text or "")
    clean_ing = _normalize_ocr_text(ingredients_text or "")

    nutrition_source = clean_nutr.strip() or _isolate_nutrition_block(clean_raw)
    used_yolo_crop = bool(clean_nutr.strip() or clean_ing.strip())

    # 1. Ekstraksi deterministik berbasis Regex (cepat & offline)
    serving_ml = _extract_serving_ml(nutrition_source)
    if serving_ml is None and clean_raw and nutrition_source != clean_raw:
        serving_ml = _extract_serving_ml(clean_raw)
    energy_kcal = _extract_energy_kcal(nutrition_source)
    sugar_g = _extract_grams(
        r"gula(?:\s*total)?(?:\s*/\s*sugars?)?(?:\s*\(\s*sugars?\s*\))?|total\s*sugars?|sugars?",
        nutrition_source,
    )
    sat_fat_g = _extract_grams(
        r"lemak\s*jenuh(?:\s*/\s*saturated\s*fat)?(?:\s*\(\s*saturated\s*fat\s*\))?|saturated\s*fat|sat\.?\s*fat",
        nutrition_source,
    )
    sodium_mg = _extract_sodium_mg(nutrition_source)

    ingredients = (
        _extract_ingredients(clean_ing, allow_headerless=True)
        if clean_ing.strip()
        else []
    )
    if not ingredients and clean_raw:
        ingredients = _extract_ingredients(clean_raw, allow_headerless=False)

    parser_method = "yolo_crop_regex" if used_yolo_crop else "regex_local"

    # 2. Penyempurnaan Hybrid LLM (menangani kolom terpisah & typo OCR tanpa mengirim foto)
    if use_llm and settings.is_llm_configured:
        llm_data = _parse_with_llm(clean_raw, clean_nutr, clean_ing)
        if llm_data:
            llm_serving = _safe_non_negative_float(llm_data.get("serving_size_ml"))
            llm_sugar = _safe_non_negative_float(llm_data.get("sugar_g"))
            llm_energy = _safe_non_negative_float(llm_data.get("energy_kcal"))
            llm_sodium = _safe_non_negative_float(llm_data.get("sodium_mg"))
            llm_sat_fat = _safe_non_negative_float(llm_data.get("sat_fat_g"))

            if llm_serving is not None and llm_serving > 0:
                serving_ml = llm_serving
            if llm_sugar is not None:
                sugar_g = llm_sugar
            if llm_energy is not None:
                energy_kcal = llm_energy
            if llm_sodium is not None:
                sodium_mg = llm_sodium
            if llm_sat_fat is not None:
                sat_fat_g = llm_sat_fat

            raw_llm_ing = llm_data.get("ingredients")
            if isinstance(raw_llm_ing, list):
                cleaned_llm_ing = [
                    str(item).strip()
                    for item in raw_llm_ing
                    if str(item).strip() and len(str(item).strip()) <= 80
                ]
                if cleaned_llm_ing:
                    ingredients = cleaned_llm_ing

            parser_method = "yolo_hybrid_llm" if used_yolo_crop else "hybrid_llm"

    is_solid_food = serving_ml is None and (
        _detect_solid_food_serving(nutrition_source)
        or _detect_solid_food_serving(clean_raw)
    )

    warnings: List[str] = []
    if is_solid_food:
        warnings.append(
            "Takaran saji bersatuan gram (kemungkinan makanan padat). Sadar Gula dirancang untuk minuman kemasan (mL)."
        )
    elif serving_ml is None:
        warnings.append("Takaran saji (mL) belum terbaca; isi lewat Edit.")
    if energy_kcal is None:
        warnings.append("Energi belum terbaca (sementara 0).")
    if sugar_g is None:
        warnings.append("Gula belum terbaca (sementara 0).")
    if sat_fat_g is None:
        warnings.append("Lemak jenuh belum terbaca (sementara 0).")
    if sodium_mg is None:
        warnings.append("Natrium belum terbaca (sementara 0).")
    if not ingredients:
        warnings.append("Komposisi belum terbaca.")

    explicit_items = _extract_explicit_ingredients(ingredients)
    has_water, water_rank = _detect_water_rank(ingredients)
    final_name = (drink_name or "").strip() or "Minuman Tanpa Nama"

    logger.info(
        "[PARSER %s] serving=%s sugar=%s energy=%s sodium=%s sat_fat=%s ing=%d",
        parser_method,
        serving_ml,
        sugar_g,
        energy_kcal,
        sodium_mg,
        sat_fat_g,
        len(ingredients),
    )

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
        parser_method=parser_method,
        warnings=warnings,
    )
