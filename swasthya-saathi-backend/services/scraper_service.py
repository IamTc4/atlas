"""
services/scraper_service.py — Web scraper for fetching generic Health Schemes
It fetches scheme details (name, eligibility, benefits) and saves to SQLite.
"""

import requests
from bs4 import BeautifulSoup
import logging
from sqlalchemy.orm import Session
from database import SessionLocal, Scheme

logger = logging.getLogger("scraper_service")

# A mock target or real target (Wikipedia for mock purposes since actual govt portals might block bots)
TARGET_URL = "https://en.wikipedia.org/wiki/List_of_government_schemes_in_India"

def scrape_and_update_db():
    """
    Scrape schemes from the target URL and update the SQLite database.
    Falls back to curated mock data if the remote URL is blocked.
    """
    logger.info(f"Starting web scrape from {TARGET_URL}")
    db = SessionLocal()
    schemes_found = []

    # ── Attempt live scrape ───────────────────────────────────────────────────
    try:
        headers = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"}
        response = requests.get(TARGET_URL, headers=headers, timeout=5)
        response.raise_for_status()
        soup = BeautifulSoup(response.text, 'html.parser')
        tables = soup.find_all('table', class_='wikitable')

        for table in tables:
            rows = table.find_all('tr')
            for row in rows[1:]:
                cols = row.find_all('td')
                if len(cols) >= 3:
                    name = cols[0].get_text(strip=True)
                    benefit = cols[1].get_text(strip=True) if len(cols) > 1 else ""
                    eligibility = cols[2].get_text(strip=True) if len(cols) > 2 else ""
                    if len(name) > 5:
                        scheme_id = "scrape_" + "".join(e for e in name[:15] if e.isalnum()).lower()
                        schemes_found.append({
                            "id": scheme_id,
                            "name_en": name,
                            "benefit_en": benefit[:200],
                            "eligibility_rules": {"general": eligibility[:200]},
                            "scheme_type": "general",
                        })
    except Exception as e:
        logger.warning(f"Live scrape failed ({e}). Using curated mock data.")

    # ── Fallback to curated mock data if scrape returned nothing ─────────────
    if not schemes_found:
        schemes_found = [
            {
                "id": "scrape_mock_1",
                "name_en": "Pradhan Mantri Swasthya Suraksha Yojana",
                "benefit_en": "Correction of regional imbalances in affordable tertiary healthcare.",
                "eligibility_rules": {"general": "All citizens needing tertiary care in AIIMS hospitals."},
                "scheme_type": "national",
            },
            {
                "id": "scrape_mock_2",
                "name_en": "Ayushman Bharat — Pradhan Mantri Jan Arogya Yojana",
                "benefit_en": "Health cover of Rs 5 lakh per family per year for secondary and tertiary hospitalization.",
                "eligibility_rules": {"income_category": "bpl", "general": "SECC database identified families."},
                "scheme_type": "national",
            },
            {
                "id": "scrape_mock_3",
                "name_en": "Janani Suraksha Yojana",
                "benefit_en": "Cash incentive to institutional delivery and ASHA workers to reduce maternal and neonatal mortality.",
                "eligibility_rules": {"health_concern": "maternal_health", "income_category": "bpl"},
                "scheme_type": "maternal",
            },
            {
                "id": "scrape_mock_4",
                "name_en": "Pradhan Mantri Matru Vandana Yojana",
                "benefit_en": "Rs 5000 maternity benefit to pregnant and lactating mothers.",
                "eligibility_rules": {"health_concern": "maternal_health"},
                "scheme_type": "maternal",
            },
        ]

    # ── Persist to database ───────────────────────────────────────────────────
    try:
        added_count = 0
        for s in schemes_found:
            existing = db.query(Scheme).filter(Scheme.id == s["id"]).first()
            if not existing:
                db.add(Scheme(
                    id=s["id"],
                    name_en=s["name_en"],
                    benefit_en=s["benefit_en"],
                    eligibility_rules=s.get("eligibility_rules", {}),
                    scheme_type=s.get("scheme_type", "general"),
                    documents_required=["Aadhaar"],
                ))
                added_count += 1
        db.commit()
        logger.info(f"Database updated. Added {added_count} new schemes.")
        return {"success": True, "added_count": added_count, "total_scraped": len(schemes_found)}
    except Exception as e:
        logger.error(f"DB write failed: {e}")
        return {"success": False, "error": str(e)}
    finally:
        db.close()
