"""
services/local_agent_service.py — Local AI orchestrator (Offline / 2G)
Uses basic local models or NLP heuristics fallback when external API (Gemini/Groq) fails or is disabled.
"""

import logging
from typing import List, Dict

logger = logging.getLogger("local_agent_service")

LOCAL_MODEL_AVAILABLE = False
try:
    from transformers import pipeline
    LOCAL_MODEL_AVAILABLE = True
except Exception:
    pass  # transformers version conflict — use keyword heuristics only



class LocalAgentService:
    def __init__(self):
        self.is_offline = True
        logger.info(f"Local Offline Agent initialized. HF Transformers available: {LOCAL_MODEL_AVAILABLE}")

    def process_utterance(self, text: str, chat_history: List[Dict] = None) -> str:
        """
        Process the offline utterance.
        """
        text_lower = text.lower()
        
        # Simple offline keyword heuristics
        if any(w in text_lower for w in ["scheme", "yojana", "help", "benefit"]):
            return "This is a local offline response: I can help you with schemes. Could you please specify your district and state?"
        elif any(w in text_lower for w in ["hospital", "clinic", "doctor"]):
            return "This is a local offline response: You are looking for a hospital. The closest generic PHC is available in your district registry."
        elif any(w in text_lower for w in ["pregnant", "pregnancy", "baby"]):
            return "This is a local offline response: For pregnancy support, please ensure you check the Pradhan Mantri Surakshit Matritva Abhiyan (PMSMA)."
        
        return "I am operating in Offline 2G mode. I received your message but need more specific keywords (like 'scheme' or 'hospital') to assist you locally."

local_agent_service = LocalAgentService()
