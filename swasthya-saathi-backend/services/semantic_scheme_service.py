"""
services/semantic_scheme_service.py — Semantic Scheme Matching via RAG
Uses sentence-transformers (all-MiniLM-L6-v2) to embed citizen profiles and
government schemes into a dense vector space, then ranks by cosine similarity.
Replaces brittle rule-based if-else matching.
"""

import logging
import numpy as np
from typing import List, Dict

logger = logging.getLogger("semantic_scheme_service")


def _cosine_similarity(a: np.ndarray, b: np.ndarray) -> float:
    norm_a = np.linalg.norm(a)
    norm_b = np.linalg.norm(b)
    if norm_a == 0 or norm_b == 0:
        return 0.0
    return float(np.dot(a, b) / (norm_a * norm_b))


class SemanticSchemeService:
    def __init__(self):
        self.model = None
        self.scheme_embeddings: List[Dict] = []  # {"scheme_id": ..., "text": ..., "embedding": np.array}
        self._load_model()

    def _load_model(self):
        """Lazy-load the sentence-transformer model."""
        try:
            from sentence_transformers import SentenceTransformer
            # local_files_only=True uses cached model, avoids httpx timeout on startup
            try:
                self.model = SentenceTransformer("all-MiniLM-L6-v2", local_files_only=True)
                logger.info("✅ Semantic Scheme Service: all-MiniLM-L6-v2 loaded from cache.")
            except Exception:
                # First run — no cache yet, allow download
                self.model = SentenceTransformer("all-MiniLM-L6-v2")
                logger.info("✅ Semantic Scheme Service: all-MiniLM-L6-v2 downloaded and loaded.")
        except Exception as e:
            logger.warning(f"⚠️ Semantic model load failed: {e}. Matching will be disabled.")

    def index_schemes(self, schemes: List[Dict]):
        """
        Pre-embed all schemes from the database.
        Call this at startup or after scraper populates new schemes.
        schemes: list of dicts with at least {'id', 'name_en', 'benefit_en', 'eligibility_rules'}
        """
        if not self.model:
            logger.warning("Semantic model unavailable; skipping scheme indexing.")
            return

        self.scheme_embeddings = []
        texts = []
        for s in schemes:
            # Build rich text representation for each scheme
            rules = s.get("eligibility_rules") or {}
            rules_str = "; ".join(f"{k}: {v}" for k, v in rules.items() if v)
            text = (
                f"{s.get('name_en', '')}. "
                f"{s.get('benefit_en', '')}. "
                f"Eligibility: {rules_str}"
            )
            texts.append(text)
            self.scheme_embeddings.append({"scheme_id": s["id"], "text": text, "scheme": s})

        if texts:
            embeddings = self.model.encode(texts, batch_size=32, normalize_embeddings=True)
            for i, emb in enumerate(embeddings):
                self.scheme_embeddings[i]["embedding"] = emb

        logger.info(f"✅ Indexed {len(self.scheme_embeddings)} schemes into semantic vector store.")

    def match(self, citizen_profile: Dict, language: str = "en", top_k: int = 5) -> List[Dict]:
        """
        Semantically match citizen profile to the top-k most relevant schemes.
        citizen_profile: dict with keys like name, income_category, health_concern, occupation, etc.
        Returns a ranked list of matched scheme dicts with similarity scores.
        """
        if not self.model or not self.scheme_embeddings:
            logger.warning("Semantic matching unavailable — no model or index. Returning empty.")
            return []

        # Build a natural-language query from the citizen profile
        query = self._profile_to_query(citizen_profile, language)
        logger.info(f"Semantic query: '{query}'")

        query_embedding = self.model.encode(query, normalize_embeddings=True)

        # Score all schemes
        scored = []
        for entry in self.scheme_embeddings:
            sim = _cosine_similarity(query_embedding, entry["embedding"])
            scored.append({**entry["scheme"], "similarity_score": round(sim, 4)})

        # Sort descending and return top_k
        scored.sort(key=lambda x: x["similarity_score"], reverse=True)
        results = scored[:top_k]

        # Format output consistently with the existing scheme_service
        return [self._format_result(s, language) for s in results]

    def _profile_to_query(self, profile: Dict, language: str) -> str:
        """Convert structured citizen profile dict to a natural language query string."""
        parts = []
        if profile.get("name"):
            parts.append(f"I am {profile['name']}")
        if profile.get("age"):
            parts.append(f"I am {profile['age']} years old")
        if profile.get("occupation"):
            parts.append(f"I work as a {profile['occupation']}")
        if profile.get("income_category"):
            cat = profile["income_category"]
            label = {"bpl": "below poverty line", "low": "low income"}.get(cat, cat)
            parts.append(f"I am {label}")
        if profile.get("health_concern"):
            parts.append(f"I have a health concern related to {profile['health_concern']}")
        if profile.get("district"):
            parts.append(f"I live in {profile['district']}")
        if profile.get("state"):
            parts.append(f"in {profile['state']} state")
        if profile.get("free_text"):
            # Allow direct free-text queries: "I am a pregnant farmer and need financial help"
            parts.append(profile["free_text"])

        return ". ".join(parts) if parts else "health schemes for Indian citizens"

    def _format_result(self, s: Dict, language: str) -> Dict:
        name = s.get(f"name_{language}") or s.get("name_en", "")
        benefit = s.get(f"benefit_{language}") or s.get("benefit_en", "")
        return {
            "scheme_id": s.get("id"),
            "name": s.get("id"),
            "name_local": name,
            "benefit_summary": benefit or "",
            "similarity_score": s.get("similarity_score", 0),
            "eligibility_reason": (
                f"Matched semantically with {round(s.get('similarity_score', 0)*100, 1)}% relevance."
                if language == "en" else
                f"आपकी प्रोफ़ाइल से {round(s.get('similarity_score', 0)*100, 1)}% मिलान।"
            ),
            "documents_required": s.get("documents_required") or ["Aadhaar"],
            "website": s.get("website"),
            "priority": "HIGH" if (s.get("similarity_score") or 0) > 0.7 else "MEDIUM",
        }


semantic_scheme_service = SemanticSchemeService()
