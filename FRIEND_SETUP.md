# Swasthya Saathi — Friend's Setup Guide (Ground Machine)
## Goal: Run the Flutter app on your laptop that talks to Sharvil's server

---

## Step 1 — Get the code
Make sure you're in the `atlas/` directory (same repo).

---

## Step 2 — Find the server IP
Ask Sharvil to run this on **his** laptop:
```powershell
ipconfig | findstr "IPv4"
# e.g. → 192.168.1.100
```

Then update **one line** in the Flutter app:

**File:** `lib/services/swasthya_api_service.dart`  
**Line ~10:**
```dart
static const String _serverIp = '192.168.1.100'; // ← change this
```

---

## Step 3 — Install Flutter dependencies
```bash
flutter pub get
```

**Required packages** (check `pubspec.yaml` has these):
```yaml
dependencies:
  http: ^1.2.0
  google_fonts: ^6.2.1
  firebase_core: ^2.24.2
  firebase_auth: ^4.16.0
  firebase_messaging: ^14.7.9
  provider: ^6.1.1
```

---

## Step 4 — Run the app
```bash
flutter run
```

Or build APK:
```bash
flutter build apk --debug
# Install on Android: flutter install
```

---

## Step 5 — Test the connection
Once app opens → Home screen shows **green ✅ Backend connected** at the bottom.

If it shows red ❌ → check:
1. Both laptops on **same WiFi network**
2. Server IP is correct in `swasthya_api_service.dart`
3. Sharvil's backend is running (`uvicorn main:app --host 0.0.0.0 --port 8000`)
4. Windows Firewall: allow Python/uvicorn on port 8000

---

## App Flow

### 🟦 Citizen Mode (PS11)
1. Select language (Hindi/Marathi/Tamil/English)
2. Enter citizen profile (age, pregnant, income, district)
3. Tap **"Find Schemes"** → shows 3–5 eligible government schemes with enrollment steps
4. Tap **"Find Hospital"** → shows nearest PHC/CHC with distance & phone
5. Tap **"Generate PDF"** → WhatsApp-shareable summary text

### 🟥 Worker Mode (PS9)
1. Enter patient name + ANM name
2. Adjust sliders: BP, MUAC, Hb, FHR, weeks of gestation
3. Toggle symptoms: oedema, headache, bleeding, convulsions
4. Tap **"Assess Patient"** → shows risk level + clinical rationale
5. Tap **"Generate Referral"** → referral slip with facility + urgency

---

## Sharvil's Backend Commands (for his reference)
```bash
cd c:\work\atlas\swasthya-saathi-backend

# One-time setup:
pip install -r requirements.txt
python seed_data.py
python train_risk_model.py

# Start server:
uvicorn main:app --host 0.0.0.0 --port 8000 --reload

# Health check:
curl http://localhost:8000/health
curl http://localhost:8000/api/v1/schemes/list
```

---

## Demo Script (8 Minutes)

| Time | Action |
|------|--------|
| 0:00–2:00 | **Citizen Flow** — Select Hindi → Enter "Pregnant, 28 weeks, BPL, Raigad" → Match schemes → Show JSY + PMMVY cards with enrollment steps → Find PHC Khopoli 2.1 km → Generate WhatsApp text |
| 2:00–4:00 | **Worker Flow** — Enter BP 150/100 → Set 32 weeks → Toggle oedema ON → Tap Assess → Show HIGH RISK "Preeclampsia" with clinical rationale → Generate referral to CHC Pen |
| 4:00–5:00 | **Language Switch** — Switch to Marathi → same flow → content in Marathi |
| 5:00–6:00 | **Neonatal** — Worker mode → toggle Neonate ON → Birth weight 2.2 kg → LBW warning → assess |
| 6:00–8:00 | **Backend Demo** — Show FastAPI docs at `http://SERVER_IP:8000/docs` → Show Swagger UI → Run a curl test |

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| Red ❌ backend status | Check server IP + port 8000 open |
| Schemes return empty | Run `python seed_data.py` on server |
| CDSS gives error | Run `python train_risk_model.py` on server |
| App won't build | Run `flutter doctor` to check SDK |
| Font issues | Run `flutter pub get` again |

---

*Swasthya Saathi — Making health accessible to everyone. In their language. At their pace.*
