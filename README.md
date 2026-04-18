# Swasthya Saathi 🏥
**AI-Powered Health Navigator for Last-Mile Access**
 + PS11 (Multilingual Voice-AI for Marginalised Communities)

---

## 🚀 Quick Start (Hackathon — 30 Minutes)

### 1. Backend (Sharvil's laptop)
```powershell
cd swasthya-saathi-backend
pip install -r requirements.txt
python seed_data.py         # populate schemes + facilities
python train_risk_model.py  # train ML risk classifier
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```
Verify: `http://localhost:8000/docs` should open Swagger UI.

### 2. Flutter App (Friend's laptop)
```bash
# 1. Update server IP in lib/services/swasthya_api_service.dart line 10
flutter pub get
flutter run
```

### 3. ASHA Portal (Optional deploy)
```bash
cd asha_portal
npm install
npm start           # dev server at localhost:3000
npm run deploy      # Firebase Hosting deploy
```

---

## 📁 Project Structure

```
atlas/
├── swasthya-saathi-backend/     # FastAPI backend (Python)
│   ├── main.py                  # App entry point + all routers
│   ├── firebase_config.py       # Firebase Admin SDK + Firestore helpers
│   ├── services/
│   │   ├── cdss_service.py      # Hybrid ML + rule-based CDSS engine
│   │   ├── scheme_service.py    # Government scheme matching
│   │   ├── context_manager.py   # Multi-turn conversation state
│   │   ├── emotion_detector.py  # Voice urgency / emergency detection
│   │   ├── interrupt_handler.py # Barge-in / voice interrupt classification
│   │   ├── tts_service.py       # gTTS + pyttsx3 text-to-speech
│   │   └── translate_service.py # Multilingual translation
│   ├── routers/
│   │   ├── cdss.py              # POST /api/v1/cdss/assess
│   │   ├── schemes.py           # POST /api/v1/schemes/match
│   │   ├── facilities.py        # POST /api/v1/facilities/nearest
│   │   ├── referral.py          # POST /api/v1/referral/generate
│   │   ├── speech.py            # POST /api/v1/speech/transcribe + /tts
│   │   ├── nlp.py               # POST /api/v1/nlp/parse
│   │   ├── abdm.py              # FHIR-compatible patient records
│   │   ├── language.py          # POST /api/v1/language/translate
│   │   ├── escalate.py          # POST /api/v1/escalate/trigger
│   │   └── summary.py           # POST /api/v1/summary/generate
│   ├── data/
│   │   ├── schemes_seed.json    # 8 government health schemes
│   │   ├── facilities_mh.json   # Maharashtra PHC/CHC locations
│   │   └── facilities_tn.json   # Tamil Nadu facilities
│   ├── ml_models/               # Trained risk_model.pkl (after training)
│   └── requirements.txt
│
├── lib/                         # Flutter mobile app
│   ├── main.dart                # App entry — Swasthya Saathi branding
│   ├── pages/
│   │   ├── swasthya_home.dart   # Home: Citizen + Worker mode cards
│   │   ├── citizen_flow.dart    # PS11: Scheme matching + facility finder
│   │   ├── worker_flow.dart     # PS9: Vitals + CDSS + referral
│   │   └── asha_dashboard.dart  # ASHA live escalation dashboard
│   └── services/
│       ├── swasthya_api_service.dart  # FastAPI backend client (all endpoints)
│       ├── firebase_service.dart      # Firestore CRUD + real-time streams
│       └── speech_service.dart        # STT/TTS + Whisper fallback
│
├── asha_portal/                 # React ASHA Training Portal
│   ├── src/
│   │   ├── App.js               # 4-tab portal: Dashboard, Training, Schemes, Alerts
│   │   ├── components/
│   │   │   ├── SchemeCard.jsx   # Expandable scheme detail card
│   │   │   └── Quiz.jsx         # Interactive training quiz (70% pass threshold)
│   │   └── firebase.js          # Firestore config + helpers
│   └── package.json
│
├── ivr/                         # Twilio IVR phone integration
│   ├── twilio_handler.py        # FastAPI router for Twilio webhooks
│   └── ivr_flow.py              # 15-state conversation state machine
│
├── firebase.json                # Firebase Hosting + Firestore config
├── firestore.rules              # Security rules (role-based RBAC)
├── firestore.indexes.json       # Composite indexes for 10 collections
└── FRIEND_SETUP.md              # Friend's machine setup guide
```

---

## 🏗️ Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│                    SWASTHYA SAATHI                               │
│                                                                  │
│  ┌─────────────┐  ┌──────────────┐  ┌────────────────────────┐  │
│  │ Flutter App  │  │  ASHA Portal │  │    Twilio IVR          │  │
│  │ (Citizen +  │  │  (React SPA) │  │ (phone-based access)   │  │
│  │  Worker UI) │  │   Firebase   │  │    ivr_flow.py         │  │
│  └──────┬──────┘  │   Hosting   │  └───────────┬────────────┘  │
│         │         └──────┬───────┘              │               │
│         └────────────────▼──────────────────────┘               │
│                     FastAPI Backend                              │
│         ┌───────────────────────────────────────────┐           │
│         │  /cdss   /schemes  /facilities  /referral  │           │
│         │  /speech  /nlp  /abdm  /escalate  /summary │           │
│         └──────┬──────────────────────────┬──────────┘           │
│                │                          │                      │
│         ┌──────▼──────┐          ┌────────▼────────┐            │
│         │  SQLite DB  │          │ Firebase Firestore│            │
│         │ (offline)   │          │ (real-time sync) │            │
│         └─────────────┘          └─────────────────┘            │
└──────────────────────────────────────────────────────────────────┘
```

---

## 🩺 Clinical Decision Support (PS9)

### Risk Thresholds (WHO/FOGSI)
| Parameter | Normal | High Risk | Critical |
|-----------|--------|-----------|----------|
| BP | <130/85 | ≥140/90 | ≥160/110 |
| Hb | ≥10 g/dL | <10 | <7 (severe) |
| MUAC | ≥23 cm | <23 (MAM) | <21 (SAM) |
| FHR | 110–160 bpm | <110 or >160 | <100 or >180 |
| Birth weight | ≥2.5 kg | <2.5 (LBW) | <1.5 (VLBW) |

### API Usage
```bash
curl -X POST http://localhost:8000/api/v1/cdss/assess \
  -H "Content-Type: application/json" \
  -d '{"bp_systolic":150,"bp_diastolic":100,"weeks_gestation":32,
       "muac_cm":20,"hb_gdl":8,"oedema":true,"language":"hi"}'
```

---

## 🏥 Government Schemes (PS11)

| Scheme | Benefit | Eligibility |
|--------|---------|-------------|
| JSY | ₹1,400 for institutional delivery | BPL women, 19+ |
| PMMVY | ₹5,000 (3 instalments) | First child |
| JSSK | Free maternal/neonatal care | All pregnant women |
| PM Suraksha | ₹2L insurance | BPL, 18–70 |
| Anemia Mukt | Iron supplements | All pregnant |
| POSHAN 2.0 | Nutrition support | Pregnant/lactating |
| Rashtriya Vayoshri | Elderly disability aids | 60+, BPL |
| Ayushman Bharat | ₹5L/year insurance | BPL families |

---

## 🌐 Supported Languages

| Code | Language | Script | TTS Voice |
|------|----------|--------|-----------|
| `hi` | Hindi | Devanagari | Polly.Aditi |
| `mr` | Marathi | Devanagari | Polly.Aditi |
| `ta` | Tamil | Tamil | Polly.Raveena |
| `en` | English | Latin | Polly.Raveena |

---

## 📡 API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/health` | Server health check |
| POST | `/api/v1/cdss/assess` | CDSS risk assessment |
| POST | `/api/v1/schemes/match` | Match govt schemes |
| GET | `/api/v1/schemes/list` | All schemes (for caching) |
| POST | `/api/v1/facilities/nearest` | Find nearest PHC/CHC |
| POST | `/api/v1/referral/generate` | Generate referral PDF |
| POST | `/api/v1/summary/generate` | Entitlement PDF + WhatsApp text |
| POST | `/api/v1/speech/transcribe` | Upload audio → transcript |
| POST | `/api/v1/speech/tts` | Text → speech (base64 audio) |
| POST | `/api/v1/nlp/parse` | Parse intent + entities |
| POST | `/api/v1/language/translate` | Text translation |
| POST | `/api/v1/escalate/trigger` | Trigger worker alert |
| POST | `/api/v1/abdm/patient/create` | Create ABDM patient record |
| POST | `/api/v1/abdm/visit/record` | Record clinical visit |
| GET | `/api/v1/abdm/patient/{id}/history` | Get patient history |

---

## 🔥 Firebase Collections

| Collection | Purpose |
|------------|---------|
| `sessions` | Conversation sessions (all channels) |
| `patients` | ABDM-compatible patient records |
| `cdss_assessments` | Immutable CDSS history |
| `referrals` | Referral documents |
| `escalations` | Real-time ASHA alerts |
| `schemes_cache` | Offline-first scheme data |
| `ivr_calls` | IVR call logs |
| `consent_logs` | DPDPA compliance |
| `quiz_results` | ASHA training scores |
| `training_modules` | Quiz content |

---

## 🎬 8-Minute Demo Script

| 0:00–2:00 | **Citizen Flow** — Hindi → Pregnant + BPL → JSY + PMMVY schemes → Nearby PHC → WhatsApp text |
| 2:00–4:00 | **Worker CDSS** — BP 150/100 + Oedema → HIGH RISK "Preeclampsia" + clinical rationale → Referral slip |
| 4:00–5:00 | **Language Switch** — Same flow in Marathi |
| 5:00–6:00 | **Neonatal Mode** — 2.2 kg birth weight → LBW alert → SNCU referral |
| 6:00–7:00 | **ASHA Dashboard** — Live escalation notification → Acknowledge |
| 7:00–8:00 | **API Swagger Demo** — `http://SERVER:8000/docs` → live CDSS curl test |

---

## ⚙️ Environment Variables

```bash
# .env in swasthya-saathi-backend/
PORT=8000
FIREBASE_SERVICE_ACCOUNT_JSON={"type":"service_account",...}  # or use serviceAccountKey.json
TWILIO_ACCOUNT_SID=ACxxx
TWILIO_AUTH_TOKEN=xxx
TWILIO_PHONE_NUMBER=+91XXXXXXXXXX
```

---

## 🛠️ Troubleshooting

| Problem | Solution |
|---------|---------|
| Backend `ModuleNotFoundError` | `pip install -r requirements.txt` |
| `risk_model.pkl` not found | `python train_risk_model.py` |
| Empty schemes | `python seed_data.py` |
| Firebase `credentials not found` | Place `serviceAccountKey.json` in `swasthya-saathi-backend/` |
| Flutter backend offline | Update `_serverIp` in `swasthya_api_service.dart` |
| ASHA portal blank | Check `REACT_APP_FIREBASE_*` env vars in `asha_portal/.env` |

---

*Built for the Hackathon — Making healthcare accessible at the last mile. In their language. At their pace.*
