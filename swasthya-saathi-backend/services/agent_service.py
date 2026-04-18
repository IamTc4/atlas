"""
services/agent_service.py — AI Orchestrator (LangChain ReAct Agent)
Supports Groq (llama-3.3-70b-versatile) and Google Gemini as LLM backends.
Uses ReAct format (Action/Action Input) which works reliably with both providers.
"""

import os
import uuid
import base64
import logging
from typing import List, Dict, Any, Optional

from langchain_google_genai import ChatGoogleGenerativeAI
from langchain.agents import AgentExecutor, create_react_agent
from langchain.prompts import PromptTemplate
from langchain.tools import tool
from sqlalchemy.orm import Session

from database import SessionLocal, Facility
from services.scheme_service import match_schemes
from services.facility_service import find_nearest
from services.nlp_service import extract_entities
from services.pdf_service import generate_entitlement_pdf

logger = logging.getLogger("agent_service")


# ─── ReAct System Prompt ──────────────────────────────────────────────────────
# This format is understood by both Groq/Llama and Gemini models.

_REACT_SYSTEM = """\
You are Swasthya Saathi, a rural Health Navigator for PS11 — Multilingual Voice-AI Health Navigator.
Your mission: help marginalized citizens find government health schemes and nearby facilities.

You have access to the following tools:

{tools}

STRICT FORMAT — always use EXACTLY this format when using a tool:

Thought: <your reasoning>
Action: <tool_name>
Action Input: <plain text input — do NOT use JSON>
Observation: <tool result>
... (repeat Thought/Action/Action Input/Observation as needed)
Thought: I now know the final answer.
Final Answer: <your final answer to the user>

Rules:
- Available tool names: {tool_names}
- NEVER output JSON or markdown code blocks.
- Respond in the user's language (Hindi, Marathi, Tamil, or English).
- Keep your final answer short and practical for rural/low-literacy users.
- If a tool returns "No matching", give a helpful general answer without calling tools again.
"""


# ─── Tool Definitions ─────────────────────────────────────────────────────────

@tool
def medical_scheme_search(query: str, language: str = "hi") -> str:
    """
    Search government health schemes based on a query or citizen profile description.
    Returns scheme names, benefits, and enrollment steps in plain language.
    Input: plain text query like 'pregnant BPL woman from Pune'.
    """
    db = SessionLocal()
    try:
        profile = extract_entities(query)
        profile["language"] = language
        schemes = match_schemes(profile, language, db)
        if not schemes:
            return "No matching schemes found. Try describing the citizen's age, income, or health condition."

        results = []
        for s in schemes[:3]:
            steps = s.get("enrollment_steps") or s.get("enrollment_steps_en") or []
            steps_text = "\n".join(
                [f"Step {i+1}: {step}" for i, step in enumerate(steps[:3])]
            ) or "Contact your nearest ASHA worker or PHC."
            name = s.get("name_local") or s.get("name_en") or s.get("name", "Scheme")
            benefit = s.get("benefit_summary") or s.get("benefit_en") or "Health support available"
            docs = ", ".join(s.get("documents_required") or []) or "Aadhaar card"
            results.append(
                f"Scheme: {name}\n"
                f"Benefit: {benefit}\n"
                f"How to apply:\n{steps_text}\n"
                f"Documents needed: {docs}"
            )
        return "\n\n---\n\n".join(results)
    finally:
        db.close()


@tool
def find_appropriate_facilities(district: str, state: str, required_service: str = "") -> str:
    """
    Find nearest government health facilities (PHC/CHC/DH) for a given district and state.
    Optionally filter by required service like 'delivery', 'blood bank', 'ICU', 'mental health'.
    Input: district name, state name (e.g. MH or TN), optional service type.
    """
    db = SessionLocal()
    try:
        query = db.query(Facility).filter(
            Facility.district.ilike(f"%{district}%"),
            Facility.state.ilike(f"%{state}%"),
        )
        facilities = query.all()

        if required_service:
            facilities = [
                f for f in facilities
                if any(required_service.lower() in s.lower() for s in (f.services or []))
            ]

        if not facilities:
            return (
                f"No facilities found in {district}, {state}"
                + (f" for '{required_service}'" if required_service else "")
                + ". Try a nearby district or contact 104 health helpline."
            )

        results = []
        for f in facilities[:3]:
            services_str = ", ".join(f.services or []) or "General OPD"
            results.append(
                f"- {f.name} ({f.facility_type})\n"
                f"  Address: {f.address or district}\n"
                f"  Services: {services_str}\n"
                f"  Phone: {f.phone or 'Call 104'}"
            )
        return "\n".join(results)
    finally:
        db.close()


@tool
def generate_and_share_summary(citizen_name: str, district: str, language: str = "hi") -> str:
    """
    Generate a printable entitlement summary for a citizen showing their eligible schemes.
    Returns a public URL to the summary PDF.
    Input: citizen's name, district, and language (hi/mr/ta/en).
    """
    db = SessionLocal()
    try:
        profile = {"name": citizen_name, "district": district, "language": language}
        schemes = match_schemes(profile, language, db)

        facility = db.query(Facility).filter(
            Facility.district.ilike(f"%{district}%")
        ).first()
        facility_dict = None
        if facility:
            facility_dict = {
                "name": facility.name,
                "facility_type": facility.facility_type,
                "distance_km": 0.0,
                "phone": facility.phone,
                "address": facility.address,
            }

        pdf_b64 = generate_entitlement_pdf(
            citizen_name=citizen_name,
            schemes=schemes,
            facility=facility_dict,
            language=language,
            district=district,
        )

        from config import BASE_DIR
        summary_id = str(uuid.uuid4())[:8]
        summaries_dir = os.path.join(BASE_DIR, "static", "summaries")
        os.makedirs(summaries_dir, exist_ok=True)
        file_path = os.path.join(summaries_dir, f"{summary_id}.pdf")
        with open(file_path, "wb") as fh:
            fh.write(base64.b64decode(pdf_b64))

        public_url = os.getenv("PUBLIC_BASE_URL", "http://localhost:8000")
        view_url = f"{public_url}/api/v1/summary/view/{summary_id}"

        return f"Summary ready for {citizen_name}. View/download: {view_url}"
    except Exception as e:
        logger.error(f"generate_and_share_summary error: {e}")
        return f"Could not generate summary: {e}"
    finally:
        db.close()


# ─── Agent Orchestrator ───────────────────────────────────────────────────────

class AgentHealthService:
    def __init__(self):
        self.provider       = os.getenv("LLM_PROVIDER", "gemini").lower()
        self.google_api_key = os.getenv("GOOGLE_API_KEY", "")
        self.groq_api_key   = os.getenv("GROQ_API_KEY", "")
        self.llm            = None
        self.agent_executor = None

        self._init_llm()
        if self.llm:
            self._init_agent()

    def _init_llm(self):
        """Initialize LLM — Groq preferred, Gemini as fallback."""
        try:
            if self.provider == "groq" and self.groq_api_key:
                from langchain_groq import ChatGroq
                model = os.getenv("GROQ_MODEL", "llama-3.3-70b-versatile")
                logger.info(f"🤖 Agent LLM: Groq / {model}")
                self.llm = ChatGroq(
                    model=model,
                    groq_api_key=self.groq_api_key,
                    temperature=0.1,
                    max_tokens=1024,
                )
            elif self.google_api_key and self.google_api_key.startswith("AIza"):
                model = os.getenv("GEMINI_MODEL", "gemini-1.5-flash")
                logger.info(f"🤖 Agent LLM: Gemini / {model}")
                self.llm = ChatGoogleGenerativeAI(
                    model=model,
                    google_api_key=self.google_api_key,
                    temperature=0.1,
                    timeout=15,
                    max_retries=1,
                )
            else:
                logger.error("❌ No valid LLM API key — agent running in fallback-only mode.")
        except Exception as e:
            logger.error(f"❌ LLM init failed: {e}")

    def _init_agent(self):
        """Build ReAct agent executor with hard iteration/time limits."""
        try:
            self.tools = [
                medical_scheme_search,
                find_appropriate_facilities,
                generate_and_share_summary,
            ]

            # ReAct PromptTemplate — {tools}, {tool_names}, {input}, {agent_scratchpad}
            react_prompt = PromptTemplate.from_template(
                _REACT_SYSTEM + "\n\nUser question: {input}\n\n{agent_scratchpad}"
            )

            agent = create_react_agent(self.llm, self.tools, react_prompt)
            self.agent_executor = AgentExecutor(
                agent=agent,
                tools=self.tools,
                verbose=True,
                handle_parsing_errors=(
                    "Output not in correct format. "
                    "Use EXACTLY:\nAction: <tool>\nAction Input: <text>"
                ),
                max_iterations=5,           # stop after 5 loops — prevents infinite retry
                max_execution_time=25,      # hard 25-second wall-clock cap
                return_intermediate_steps=False,
            )
            logger.info("✅ Agent executor ready (ReAct, max_iterations=5, timeout=25s)")
        except Exception as e:
            logger.error(f"❌ Agent executor init failed: {e}")
            self.agent_executor = None

    # ── Public API ────────────────────────────────────────────────────────────

    def process_utterance(self, text: str, chat_history: List[Dict] = None) -> str:
        """
        Run the ReAct agent on the user utterance.
        Falls back to direct tool call + raw LLM if agent fails.
        """
        if self.agent_executor:
            try:
                response = self.agent_executor.invoke({
                    "input": text,
                    "chat_history": chat_history or [],
                })
                output = (response or {}).get("output", "").strip()
                if output:
                    return output
            except Exception as e:
                logger.warning(f"Agent invoke failed (using fallback): {e}")

        return self._direct_fallback(text)

    def _direct_fallback(self, query: str) -> str:
        """
        Bypass the agent: call tools directly → raw LLM → static message.
        Guarantees the user always gets *something* useful.
        """
        # 1. Direct tool call
        try:
            result = medical_scheme_search.invoke({"query": query, "language": "hi"})
            if result and "No matching" not in result:
                return result
        except Exception:
            pass

        # 2. Raw LLM (no tools)
        if self.llm:
            try:
                from langchain_core.messages import HumanMessage
                prompt = (
                    "You are Swasthya Saathi, a health navigator for rural India. "
                    "Answer briefly in Hindi or English:\n\n" + query
                )
                msg = self.llm.invoke([HumanMessage(content=prompt)])
                content = getattr(msg, "content", str(msg)).strip()
                if content:
                    return content
            except Exception as e:
                logger.error(f"Raw LLM fallback failed: {e}")

        # 3. Static safe response
        return (
            "Swasthya Saathi: Kripya apne nazdiki ASHA worker ya PHC se sampark karein. "
            "Helpline: 104. "
            "(Please contact your nearest ASHA worker or dial 104.)"
        )


# ─── Global Singleton ─────────────────────────────────────────────────────────
agent_service = AgentHealthService()
