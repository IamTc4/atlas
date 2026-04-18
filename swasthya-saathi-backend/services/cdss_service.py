"""
services/cdss_service.py — Clinical Decision Support System (CDSS)
Explainable XGBoost risk prediction with SHAP rationales.
Detects risk conditions (e.g., preeclampsia, anemia) from patient vitals.
"""

import logging
import numpy as np
from typing import Dict, List

logger = logging.getLogger("cdss_service")

# ── Feature schema (must match training order) ─────────────────────────────────
FEATURE_NAMES = [
    "age", "systolic_bp", "diastolic_bp", "blood_sugar",
    "hemoglobin", "spo2", "heart_rate", "bmi"
]

RISK_LABELS = {0: "LOW", 1: "MEDIUM", 2: "HIGH"}

# ── Thresholds for SHAP-style plain-language explanations ─────────────────────
THRESHOLDS = {
    "systolic_bp":  {"high": 140, "label_en": "Systolic BP", "label_hi": "सिस्टोलिक B.P."},
    "diastolic_bp": {"high": 90,  "label_en": "Diastolic BP", "label_hi": "डायस्टोलिक B.P."},
    "hemoglobin":   {"low":  11,  "label_en": "Hemoglobin",   "label_hi": "हीमोग्लोबिन"},
    "spo2":         {"low":  95,  "label_en": "SpO2",         "label_hi": "ऑक्सीजन स्तर"},
    "blood_sugar":  {"high": 140, "label_en": "Blood Sugar",  "label_hi": "रक्त शर्करा"},
    "heart_rate":   {"high": 100, "low": 55, "label_en": "Heart Rate", "label_hi": "हृदय गति"},
}


class CDSSService:
    def __init__(self):
        self.model = None
        self.is_trained = False
        self._try_load_or_train()

    def _try_load_or_train(self):
        """Load a production model if available, otherwise train on synthetic data."""
        import os
        model_path = os.path.join(os.path.dirname(__file__), "../models/cdss_xgb.json")
        
        try:
            import xgboost as xgb
            booster = xgb.Booster()
            if os.path.exists(model_path):
                booster.load_model(model_path)
                self.model = booster
                self.is_trained = True
                logger.info("✅ CDSS XGBoost model loaded from disk.")
            else:
                logger.info("No saved CDSS model found — training on synthetic data...")
                self._train_synthetic(model_path)
        except ImportError:
            logger.warning("⚠️ xgboost not installed. CDSS will use rule-based mode only.")
        except Exception as e:
            logger.error(f"CDSS model load/train error: {e}")

    def _train_synthetic(self, save_path: str):
        """Train an XGBoost model on synthetically generated maternal health data."""
        import xgboost as xgb
        import os

        np.random.seed(42)
        n = 1500

        age         = np.random.randint(18, 45, n)
        sbp         = np.random.normal(120, 25, n).clip(80, 200)
        dbp         = np.random.normal(80, 15, n).clip(50, 130)
        sugar       = np.random.normal(100, 35, n).clip(60, 300)
        hgb         = np.random.normal(11.5, 2.5, n).clip(5, 18)
        spo2        = np.random.normal(97, 3, n).clip(80, 100)
        hr          = np.random.normal(80, 15, n).clip(45, 130)
        bmi         = np.random.normal(23, 5, n).clip(14, 45)

        X = np.column_stack([age, sbp, dbp, sugar, hgb, spo2, hr, bmi])

        # Synthetic label logic
        y = np.zeros(n, dtype=int)
        high_risk = (sbp > 140) | (dbp > 90) | (hgb < 9) | (spo2 < 93) | (sugar > 180)
        med_risk  = (sbp > 130) | (hgb < 11) | (spo2 < 95) | (sugar > 130)
        y[med_risk]  = 1
        y[high_risk] = 2

        dtrain = xgb.DMatrix(X, label=y, feature_names=FEATURE_NAMES)
        params = {
            "objective": "multi:softmax",
            "num_class": 3,
            "max_depth": 4,
            "eta": 0.2,
            "eval_metric": "mlogloss",
        }
        self.model = xgb.train(params, dtrain, num_boost_round=100, verbose_eval=False)
        self.is_trained = True

        # Save for future loads
        os.makedirs(os.path.dirname(save_path), exist_ok=True)
        self.model.save_model(save_path)
        logger.info(f"✅ CDSS XGBoost model trained and saved to {save_path}")

    def predict(self, vitals: Dict) -> Dict:
        """
        Predict risk level and return SHAP-inspired plain-language explanation.
        vitals: dict with keys matching FEATURE_NAMES
        """
        features = [float(vitals.get(f, 0)) for f in FEATURE_NAMES]

        # ── Rule-based SHAP-style explanation (always available) ───────────────
        contributing_factors = []
        for feat, thresh_cfg in THRESHOLDS.items():
            val = vitals.get(feat)
            if val is None:
                continue
            val = float(val)
            label = thresh_cfg["label_en"]
            if "high" in thresh_cfg and val > thresh_cfg["high"]:
                contributing_factors.append({
                    "feature": label,
                    "value": val,
                    "direction": "high",
                    "threshold": thresh_cfg["high"],
                    "contribution_pct": round(min(((val - thresh_cfg["high"]) / thresh_cfg["high"]) * 100, 60), 1),
                    "explanation_en": f"{label} ({val:.0f}) is above safe threshold ({thresh_cfg['high']})",
                    "explanation_hi": f"{thresh_cfg['label_hi']} ({val:.0f}) सुरक्षित सीमा ({thresh_cfg['high']}) से अधिक है",
                })
            elif "low" in thresh_cfg and val < thresh_cfg["low"]:
                contributing_factors.append({
                    "feature": label,
                    "value": val,
                    "direction": "low",
                    "threshold": thresh_cfg["low"],
                    "contribution_pct": round(min(((thresh_cfg["low"] - val) / thresh_cfg["low"]) * 100, 60), 1),
                    "explanation_en": f"{label} ({val:.1f}) is below safe threshold ({thresh_cfg['low']})",
                    "explanation_hi": f"{thresh_cfg['label_hi']} ({val:.1f}) सुरक्षित सीमा ({thresh_cfg['low']}) से कम है",
                })

        contributing_factors.sort(key=lambda x: x["contribution_pct"], reverse=True)

        # ── XGBoost Inference ──────────────────────────────────────────────────
        risk_label = "LOW"
        risk_score = 0.0
        if self.is_trained:
            try:
                import xgboost as xgb
                dtest = xgb.DMatrix([features], feature_names=FEATURE_NAMES)
                pred = int(self.model.predict(dtest)[0])
                risk_label = RISK_LABELS[pred]
                risk_score = pred / 2.0
            except Exception as e:
                logger.warning(f"XGBoost inference error, falling back to rule-based: {e}")
                risk_label = self._rule_based_risk(vitals)

        # If no xgboost model but rules flagged high risk
        if not self.is_trained:
            risk_label = self._rule_based_risk(vitals)

        # ── Build human-readable rationale ────────────────────────────────────
        rationale_en = self._build_rationale(risk_label, contributing_factors, "en")
        rationale_hi = self._build_rationale(risk_label, contributing_factors, "hi")

        return {
            "risk_level": risk_label,
            "risk_score": risk_score,
            "contributing_factors": contributing_factors,
            "rationale": {
                "en": rationale_en,
                "hi": rationale_hi,
            },
            "recommendation": self._get_recommendation(risk_label),
            "emergency_dispatch": risk_label == "HIGH",
        }

    def _rule_based_risk(self, vitals: Dict) -> str:
        sbp = float(vitals.get("systolic_bp", 120))
        dbp = float(vitals.get("diastolic_bp", 80))
        hgb = float(vitals.get("hemoglobin", 12))
        spo2 = float(vitals.get("spo2", 98))
        if sbp > 160 or dbp > 110 or spo2 < 90 or hgb < 7:
            return "HIGH"
        if sbp > 140 or dbp > 90 or hgb < 10 or spo2 < 95:
            return "MEDIUM"
        return "LOW"

    def _build_rationale(self, risk_label: str, factors: List[Dict], lang: str) -> str:
        if not factors:
            maps = {
                "en": f"Risk level is {risk_label}. All vitals are within normal limits.",
                "hi": f"जोखिम स्तर {risk_label} है। सभी जीवन संकेत सामान्य सीमाओं के भीतर हैं।"
            }
            return maps.get(lang, maps["en"])

        top = factors[:3]
        key_field = f"explanation_{lang}" if lang in ("en", "hi") else "explanation_en"
        reasons = "; ".join(f["explanation_en"] if lang == "en" else f.get("explanation_hi", f["explanation_en"]) for f in top)

        if lang == "en":
            return f"{risk_label} risk detected because: {reasons}."
        else:
            return f"{risk_label} जोखिम पाया गया क्योंकि: {reasons}।"

    def _get_recommendation(self, risk_label: str) -> Dict:
        return {
            "LOW": {
                "en": "Continue regular monitoring. Next check-up in 4 weeks.",
                "hi": "नियमित निगरानी जारी रखें। अगली जांच 4 सप्ताह में।"
            },
            "MEDIUM": {
                "en": "Schedule a doctor's visit within 48 hours. Flag for ASHA follow-up.",
                "hi": "48 घंटों के भीतर डॉक्टर से मिलें। ASHA फॉलो-अप के लिए चिह्नित करें।"
            },
            "HIGH": {
                "en": "URGENT: Refer to facility immediately. Dispatch emergency alert to ANM/MO.",
                "hi": "अत्यावश्यक: तुरंत अस्पताल भेजें। ANM/MO को आपातकालीन अलर्ट भेजें।"
            },
        }.get(risk_label, {})


cdss_service = CDSSService()
