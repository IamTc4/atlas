"""
routers/dashboard.py — AEGIS + Swasthya Saathi Live Intelligence Dashboard
Full-stack single-page app served at /dashboard
Fetches live data from the same backend. Works from any laptop via IP.
"""

from fastapi import APIRouter
from fastapi.responses import HTMLResponse

router = APIRouter()

DASHBOARD_HTML = r"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>AEGIS + Swasthya Saathi — Live Command Center</title>
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700;800;900&family=JetBrains+Mono:wght@400;600&display=swap" rel="stylesheet">
<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.0/dist/chart.umd.min.js"></script>
<style>
  :root {
    --bg: #0a0e1a;
    --surface: #111827;
    --surface2: #1a2235;
    --border: rgba(255,255,255,0.08);
    --accent: #00d4ff;
    --accent2: #7c3aed;
    --green: #22c55e;
    --red: #ef4444;
    --orange: #f97316;
    --yellow: #eab308;
    --text: #f1f5f9;
    --muted: #94a3b8;
    --glow: 0 0 20px rgba(0,212,255,0.15);
  }

  * { margin: 0; padding: 0; box-sizing: border-box; }

  body {
    font-family: 'Inter', sans-serif;
    background: var(--bg);
    color: var(--text);
    min-height: 100vh;
    overflow-x: hidden;
  }

  /* ── Header ── */
  header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 16px 28px;
    background: var(--surface);
    border-bottom: 1px solid var(--border);
    position: sticky; top: 0; z-index: 100;
  }
  .logo { display: flex; align-items: center; gap: 12px; }
  .logo-badge {
    background: linear-gradient(135deg, #00d4ff, #7c3aed);
    border-radius: 10px; padding: 8px 12px;
    font-weight: 900; font-size: 14px; letter-spacing: 1px; color: #fff;
  }
  .logo h1 { font-size: 18px; font-weight: 800; }
  .logo span { color: var(--accent); }
  .status { display: flex; align-items: center; gap: 8px; font-size: 13px; }
  .pulse { width: 8px; height: 8px; border-radius: 50%; background: var(--green); animation: pulse 1.5s infinite; }
  @keyframes pulse { 0%,100% { box-shadow: 0 0 0 0 rgba(34,197,94,0.5); } 50% { box-shadow: 0 0 0 6px rgba(34,197,94,0); } }

  /* ── Tabs ── */
  .tabs { display: flex; gap: 4px; padding: 0 28px; background: var(--surface); border-bottom: 1px solid var(--border); }
  .tab {
    padding: 12px 20px; cursor: pointer; font-size: 13px; font-weight: 600;
    color: var(--muted); border-bottom: 2px solid transparent;
    transition: all .2s; white-space: nowrap;
  }
  .tab:hover { color: var(--text); }
  .tab.active { color: var(--accent); border-bottom-color: var(--accent); }

  /* ── Layout ── */
  .page { display: none; padding: 24px 28px; max-width: 1400px; margin: 0 auto; }
  .page.active { display: block; }

  /* ── Cards ── */
  .card {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 16px;
    padding: 20px;
  }
  .card-title {
    font-size: 12px; font-weight: 700; color: var(--muted);
    text-transform: uppercase; letter-spacing: 1px; margin-bottom: 14px;
  }

  .grid-4 { display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px; margin-bottom: 20px; }
  .grid-3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 16px; margin-bottom: 20px; }
  .grid-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; margin-bottom: 20px; }

  .stat-card { background: var(--surface); border: 1px solid var(--border); border-radius: 16px; padding: 20px; }
  .stat-value { font-size: 32px; font-weight: 800; margin: 4px 0; }
  .stat-label { font-size: 12px; color: var(--muted); font-weight: 600; text-transform: uppercase; letter-spacing: .5px; }
  .stat-delta { font-size: 11px; margin-top: 4px; }
  .up { color: var(--green); }
  .down { color: var(--red); }

  /* ── Table ── */
  table { width: 100%; border-collapse: collapse; font-size: 13px; }
  th { text-align: left; padding: 10px 14px; color: var(--muted); font-size: 11px;
       font-weight: 700; text-transform: uppercase; letter-spacing: .5px;
       border-bottom: 1px solid var(--border); }
  td { padding: 12px 14px; border-bottom: 1px solid rgba(255,255,255,0.04); vertical-align: top; }
  tr:hover td { background: rgba(255,255,255,0.02); }

  /* ── Badges ── */
  .badge {
    display: inline-block; padding: 2px 8px; border-radius: 6px;
    font-size: 11px; font-weight: 700; text-transform: uppercase;
  }
  .badge-red { background: rgba(239,68,68,.15); color: #ef4444; }
  .badge-orange { background: rgba(249,115,22,.15); color: #f97316; }
  .badge-yellow { background: rgba(234,179,8,.15); color: #eab308; }
  .badge-green { background: rgba(34,197,94,.15); color: #22c55e; }
  .badge-blue { background: rgba(0,212,255,.15); color: #00d4ff; }
  .badge-purple { background: rgba(124,58,237,.15); color: #a78bfa; }

  /* ── AEGIS Caller Simulator ── */
  .aegis-card {
    background: linear-gradient(135deg, rgba(124,58,237,.1), rgba(0,212,255,.05));
    border: 1px solid rgba(124,58,237,.3);
    border-radius: 20px; padding: 24px;
  }
  .aegis-title {
    font-size: 20px; font-weight: 800; color: #fff; margin-bottom: 4px;
  }
  .aegis-sub { font-size: 13px; color: var(--muted); margin-bottom: 20px; }

  .scenario-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin-bottom: 16px; }
  .scenario-btn {
    padding: 10px; background: var(--surface2); border: 1px solid var(--border);
    border-radius: 12px; cursor: pointer; text-align: center;
    font-size: 12px; font-weight: 600; color: var(--text);
    transition: all .2s;
  }
  .scenario-btn:hover { border-color: var(--accent); color: var(--accent); }
  .scenario-btn.active { border-color: var(--accent); background: rgba(0,212,255,.1); }

  .dispatch-panel {
    background: var(--surface2); border-radius: 16px; padding: 20px;
    border: 1px solid var(--border); display: none;
  }
  .dispatch-panel.show { display: block; }

  .call-header {
    display: flex; align-items: center; gap: 12px; margin-bottom: 16px;
  }
  .call-icon {
    width: 44px; height: 44px; border-radius: 50%; display: flex;
    align-items: center; justify-content: center; font-size: 20px;
  }
  .call-icon.p1 { background: rgba(239,68,68,.2); animation: call-pulse 1s infinite; }
  @keyframes call-pulse { 0%,100% { box-shadow: 0 0 0 0 rgba(239,68,68,.4); } 50% { box-shadow: 0 0 0 10px rgba(239,68,68,0); } }

  .timeline { position: relative; }
  .timeline-item {
    display: flex; gap: 12px; margin-bottom: 14px; opacity: 0;
    animation: fade-in .4s forwards;
  }
  .timeline-item:nth-child(1) { animation-delay: .1s; }
  .timeline-item:nth-child(2) { animation-delay: .6s; }
  .timeline-item:nth-child(3) { animation-delay: 1.2s; }
  .timeline-item:nth-child(4) { animation-delay: 1.8s; }
  .timeline-item:nth-child(5) { animation-delay: 2.4s; }
  @keyframes fade-in { to { opacity: 1; } }

  .tl-dot {
    width: 28px; height: 28px; border-radius: 50%; flex-shrink: 0;
    display: flex; align-items: center; justify-content: center; font-size: 12px;
    margin-top: 2px;
  }
  .tl-dot.ai { background: rgba(0,212,255,.2); color: var(--accent); }
  .tl-dot.sys { background: rgba(34,197,94,.2); color: var(--green); }
  .tl-dot.caller { background: rgba(249,115,22,.2); color: var(--orange); }

  .tl-content { flex: 1; }
  .tl-label { font-size: 11px; font-weight: 700; color: var(--muted); text-transform: uppercase; margin-bottom: 2px; }
  .tl-text {
    font-size: 13px; background: var(--surface); border: 1px solid var(--border);
    border-radius: 10px; padding: 10px 14px; line-height: 1.5;
  }
  .tl-time { font-size: 10px; color: var(--muted); margin-top: 4px; font-family: 'JetBrains Mono', monospace; }

  /* ── Chatbot ── */
  .chat-container {
    background: var(--surface2); border-radius: 16px; overflow: hidden;
    border: 1px solid var(--border); display: flex; flex-direction: column; height: 500px;
  }
  .chat-header {
    padding: 14px 18px; background: var(--surface);
    border-bottom: 1px solid var(--border);
    display: flex; align-items: center; gap: 10px; font-weight: 700;
  }
  .chat-messages { flex: 1; overflow-y: auto; padding: 16px; display: flex; flex-direction: column; gap: 10px; }
  .msg { max-width: 80%; padding: 10px 14px; border-radius: 14px; font-size: 13px; line-height: 1.5; }
  .msg.ai { background: rgba(0,212,255,.1); border: 1px solid rgba(0,212,255,.2); align-self: flex-start; }
  .msg.user { background: rgba(124,58,237,.2); border: 1px solid rgba(124,58,237,.3); align-self: flex-end; }
  .msg.sys { background: rgba(34,197,94,.1); border: 1px solid rgba(34,197,94,.2); align-self: flex-start; font-size: 12px; }

  .chat-input-row { display: flex; gap: 8px; padding: 12px; background: var(--surface); border-top: 1px solid var(--border); }
  .chat-input {
    flex: 1; background: var(--surface2); border: 1px solid var(--border);
    border-radius: 10px; padding: 10px 14px; color: var(--text);
    font-size: 13px; font-family: 'Inter', sans-serif; outline: none;
  }
  .chat-input:focus { border-color: var(--accent); }
  .chat-send {
    background: var(--accent); color: #000; border: none; border-radius: 10px;
    padding: 10px 16px; font-weight: 700; font-size: 13px; cursor: pointer;
    transition: opacity .2s;
  }
  .chat-send:hover { opacity: .85; }

  .lang-select {
    background: var(--surface2); border: 1px solid var(--border); color: var(--text);
    border-radius: 8px; padding: 6px 10px; font-size: 12px;
  }

  /* ── Schemes list ── */
  .scheme-card {
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 14px; padding: 16px; margin-bottom: 12px;
    cursor: pointer; transition: border-color .2s;
  }
  .scheme-card:hover { border-color: var(--accent); }
  .scheme-card .scheme-name { font-size: 15px; font-weight: 700; color: var(--accent); margin-bottom: 4px; }
  .scheme-card .scheme-type { font-size: 11px; font-weight: 700; text-transform: uppercase;
    color: var(--muted); margin-bottom: 8px; }
  .scheme-card .scheme-benefit { font-size: 13px; color: var(--muted); line-height: 1.5; }
  .scheme-detail { display: none; margin-top: 12px; padding-top: 12px; border-top: 1px solid var(--border); }
  .scheme-detail.show { display: block; }
  .scheme-steps { list-style: none; }
  .scheme-steps li { display: flex; gap: 8px; margin-bottom: 6px; font-size: 12px; }
  .step-num {
    width: 20px; height: 20px; border-radius: 50%; background: var(--accent2);
    color: #fff; font-size: 10px; font-weight: 700; display: flex;
    align-items: center; justify-content: center; flex-shrink: 0;
  }

  /* ── Facility cards ── */
  .facility-card {
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 14px; padding: 16px; margin-bottom: 10px;
  }
  .fac-header { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 8px; }
  .fac-name { font-size: 15px; font-weight: 700; }
  .fac-dist { font-size: 13px; color: var(--accent); font-weight: 600; }
  .fac-addr { font-size: 12px; color: var(--muted); margin-bottom: 6px; }
  .fac-tags { display: flex; flex-wrap: wrap; gap: 6px; }
  .fac-tag { font-size: 11px; background: var(--surface2); border: 1px solid var(--border); border-radius: 6px; padding: 2px 7px; color: var(--muted); }

  /* ── Health check indicators ── */
  .health-row { display: flex; align-items: center; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid var(--border); }
  .health-row:last-child { border-bottom: none; }
  .health-dot { width: 8px; height: 8px; border-radius: 50%; }

  /* ── Buttons ── */
  .btn {
    padding: 9px 18px; border-radius: 10px; font-size: 13px; font-weight: 600;
    cursor: pointer; border: none; transition: all .2s; display: inline-flex; align-items: center; gap: 6px;
  }
  .btn-primary { background: var(--accent); color: #000; }
  .btn-primary:hover { opacity: .85; }
  .btn-outline { background: transparent; color: var(--accent); border: 1px solid var(--accent); }
  .btn-outline:hover { background: rgba(0,212,255,.1); }
  .btn-danger { background: rgba(239,68,68,.15); color: var(--red); border: 1px solid rgba(239,68,68,.3); }
  .btn-danger:hover { background: rgba(239,68,68,.25); }

  /* ── Loading ── */
  .loading { display: flex; align-items: center; gap: 8px; color: var(--muted); font-size: 13px; }
  .spinner { width: 14px; height: 14px; border: 2px solid var(--border); border-top-color: var(--accent); border-radius: 50%; animation: spin .7s linear infinite; }
  @keyframes spin { to { transform: rotate(360deg); } }

  /* ── Misc ── */
  .mono { font-family: 'JetBrains Mono', monospace; }
  .section-header { display: flex; align-items: center; justify-content: space-between; margin-bottom: 16px; }
  .section-title { font-size: 16px; font-weight: 700; }

  @media (max-width: 900px) {
    .grid-4 { grid-template-columns: repeat(2, 1fr); }
    .grid-3 { grid-template-columns: 1fr 1fr; }
    .grid-2 { grid-template-columns: 1fr; }
    .scenario-grid { grid-template-columns: 1fr 1fr; }
  }
</style>
</head>
<body>

<header>
  <div class="logo">
    <div class="logo-badge">AEGIS</div>
    <div>
      <h1>Swasthya <span>Saathi</span> — Command Center</h1>
      <div style="font-size:11px;color:var(--muted)">AI Health Navigator + Emergency Dispatch</div>
    </div>
  </div>
  <div class="status">
    <div class="pulse"></div>
    <span id="server-status">Connecting...</span>
    <span style="color:var(--border)">|</span>
    <span id="live-time" class="mono" style="font-size:12px"></span>
  </div>
</header>

<div class="tabs">
  <div class="tab active" onclick="showPage('overview')">📊 Overview</div>
  <div class="tab" onclick="showPage('aegis')">🚨 AEGIS Dispatch</div>
  <div class="tab" onclick="showPage('chatbot')">💬 AI Chatbot</div>
  <div class="tab" onclick="showPage('schemes')">🏥 Schemes</div>
  <div class="tab" onclick="showPage('facilities')">📍 Facilities</div>
  <div class="tab" onclick="showPage('health')">⚙️ System Health</div>
</div>

<!-- ╔══════════ PAGE: OVERVIEW ══════════╗ -->
<div class="page active" id="page-overview">
  <div class="grid-4">
    <div class="stat-card">
      <div class="stat-label">Total Schemes</div>
      <div class="stat-value" id="stat-schemes" style="color:var(--accent)">—</div>
      <div class="stat-delta up">↑ Loaded from DB</div>
    </div>
    <div class="stat-card">
      <div class="stat-label">Total Facilities</div>
      <div class="stat-value" id="stat-facilities" style="color:var(--green)">—</div>
      <div class="stat-delta up">↑ ABDM mock registry</div>
    </div>
    <div class="stat-card">
      <div class="stat-label">Languages</div>
      <div class="stat-value" style="color:var(--orange)">4</div>
      <div class="stat-delta">Hindi, Marathi, Tamil, English</div>
    </div>
    <div class="stat-card">
      <div class="stat-label">Backend Status</div>
      <div class="stat-value" id="stat-status" style="color:var(--yellow)">—</div>
      <div class="stat-delta" id="stat-url"></div>
    </div>
  </div>

  <div class="grid-2">
    <div class="card">
      <div class="card-title">Scheme Type Distribution</div>
      <canvas id="schemeChart" height="220"></canvas>
    </div>
    <div class="card">
      <div class="card-title">Language Coverage</div>
      <canvas id="langChart" height="220"></canvas>
    </div>
  </div>

  <div class="card">
    <div class="card-title">Loaded Schemes — Live from Database</div>
    <div id="overview-schemes">
      <div class="loading"><div class="spinner"></div> Loading schemes...</div>
    </div>
  </div>
</div>

<!-- ╔══════════ PAGE: AEGIS ══════════╗ -->
<div class="page" id="page-aegis">
  <div class="aegis-card">
    <div class="aegis-title">🚨 AEGIS — AI Emergency Dispatch Simulator</div>
    <div class="aegis-sub">Click a scenario to watch the AI triage, dispatch, and guide a caller in real-time</div>

    <div class="scenario-grid">
      <div class="scenario-btn" id="sc-0" onclick="runScenario(0)">❤️ Cardiac Arrest</div>
      <div class="scenario-btn" id="sc-1" onclick="runScenario(1)">🧠 Stroke (FAST+)</div>
      <div class="scenario-btn" id="sc-2" onclick="runScenario(2)">🌬️ Severe Asthma</div>
      <div class="scenario-btn" id="sc-3" onclick="runScenario(3)">🤰 Emergency Delivery</div>
      <div class="scenario-btn" id="sc-4" onclick="runScenario(4)">🔞 Hindi Caller</div>
      <div class="scenario-btn" id="sc-5" onclick="runScenario(5)">👶 Child Caller</div>
    </div>

    <div class="dispatch-panel" id="dispatch-panel">
      <div class="call-header">
        <div class="call-icon p1" id="call-icon">📞</div>
        <div>
          <div style="font-weight:700;font-size:15px" id="dispatch-title">Call In Progress</div>
          <div style="font-size:12px;color:var(--muted)" id="dispatch-meta"></div>
        </div>
        <div style="margin-left:auto;display:flex;gap:8px">
          <div class="badge badge-red" id="dispatch-priority"></div>
          <div class="badge badge-blue" id="dispatch-unit"></div>
        </div>
      </div>
      <div class="timeline" id="timeline"></div>
    </div>
  </div>

  <div style="margin-top:20px" class="grid-2">
    <div class="card">
      <div class="card-title">Priority Level Reference</div>
      <table>
        <thead><tr><th>Level</th><th>Label</th><th>Target ETA</th><th>Example</th></tr></thead>
        <tbody>
          <tr><td><span class="badge badge-red">P1</span></td><td>Life-Threatening</td><td>&lt; 4 min</td><td>Cardiac arrest, no pulse</td></tr>
          <tr><td><span class="badge badge-red">P2</span></td><td>Critical</td><td>&lt; 8 min</td><td>Stroke, severe trauma</td></tr>
          <tr><td><span class="badge badge-orange">P3</span></td><td>Serious</td><td>&lt; 15 min</td><td>Fractures, burns</td></tr>
          <tr><td><span class="badge badge-yellow">P4</span></td><td>Non-Critical</td><td>&lt; 30 min</td><td>Minor injuries</td></tr>
          <tr><td><span class="badge badge-green">P5</span></td><td>Non-Emergency</td><td>Advise/Refer</td><td>Fever, chronic pain</td></tr>
        </tbody>
      </table>
    </div>
    <div class="card">
      <div class="card-title">Dispatch Unit Reference</div>
      <table>
        <thead><tr><th>Unit</th><th>Capability</th></tr></thead>
        <tbody>
          <tr><td><span class="badge badge-red">ALS</span></td><td>Defibrillator, intubation, IV drugs</td></tr>
          <tr><td><span class="badge badge-blue">BLS</span></td><td>Basic airway, vitals, transport</td></tr>
          <tr><td><span class="badge badge-purple">CCP</span></td><td>ICU-level interventions en route</td></tr>
          <tr><td><span class="badge badge-orange">HAZMAT</span></td><td>Decontamination + treatment</td></tr>
          <tr><td><span class="badge badge-green">PED-ALS</span></td><td>Pediatric dosing, smaller airways</td></tr>
          <tr><td><span class="badge badge-purple">PRT</span></td><td>Psychiatric response, de-escalation</td></tr>
        </tbody>
      </table>
    </div>
  </div>
</div>

<!-- ╔══════════ PAGE: CHATBOT ══════════╗ -->
<div class="page" id="page-chatbot">
  <div class="grid-2">
    <div>
      <div class="section-header">
        <div class="section-title">💬 AI Health Navigator Chat</div>
        <select class="lang-select" id="chat-lang">
          <option value="en">English</option>
          <option value="hi">हिन्दी</option>
          <option value="mr">मराठी</option>
          <option value="ta">தமிழ்</option>
        </select>
      </div>
      <div class="chat-container">
        <div class="chat-header">
          <div class="pulse"></div>
          <span>Swasthya Saathi AI</span>
          <span style="margin-left:auto;font-size:11px;color:var(--muted)" id="chat-lang-display">English</div>
        </div>
        <div class="chat-messages" id="chat-messages">
          <div class="msg ai">👋 Namaste! I am Swasthya Saathi — your AI Health Navigator.<br><br>Tell me about your health needs. I can:<br>• Find government schemes you qualify for<br>• Locate nearest hospitals/PHC<br>• Help with maternal/child health<br>• Answer in Hindi, Marathi, Tamil</div>
        </div>
        <div class="chat-input-row">
          <input class="chat-input" id="chat-input" type="text" placeholder="Type in any language..." onkeydown="if(event.key==='Enter')sendChat()">
          <button class="chat-send" onclick="sendChat()">Send</button>
        </div>
      </div>
    </div>
    <div>
      <div class="section-header">
        <div class="section-title">📋 Quick Scheme Matcher</div>
      </div>
      <div class="card" style="margin-bottom:16px">
        <div class="card-title">Profile</div>
        <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">
          <label style="font-size:12px;color:var(--muted)">
            Pregnant?
            <select id="qm-pregnant" class="lang-select" style="width:100%;margin-top:4px">
              <option value="false">No</option>
              <option value="true">Yes</option>
            </select>
          </label>
          <label style="font-size:12px;color:var(--muted)">
            Income
            <select id="qm-income" class="lang-select" style="width:100%;margin-top:4px">
              <option value="bpl">BPL</option>
              <option value="apl">APL</option>
            </select>
          </label>
          <label style="font-size:12px;color:var(--muted)">
            Has Newborn?
            <select id="qm-newborn" class="lang-select" style="width:100%;margin-top:4px">
              <option value="false">No</option>
              <option value="true">Yes</option>
            </select>
          </label>
          <label style="font-size:12px;color:var(--muted)">
            Age
            <input id="qm-age" type="number" value="28" min="15" max="80"
              class="lang-select" style="width:100%;margin-top:4px">
          </label>
        </div>
        <button class="btn btn-primary" style="width:100%;margin-top:12px;justify-content:center" onclick="runSchemeMatcher()">
          🔍 Find Eligible Schemes
        </button>
      </div>
      <div id="qm-results"></div>
    </div>
  </div>
</div>

<!-- ╔══════════ PAGE: SCHEMES ══════════╗ -->
<div class="page" id="page-schemes">
  <div class="section-header">
    <div class="section-title">🏥 Government Health Schemes</div>
    <select class="lang-select" id="scheme-lang" onchange="renderSchemes()">
      <option value="en">English</option>
      <option value="hi">हिन्दी</option>
      <option value="mr">मराठी</option>
      <option value="ta">தமிழ்</option>
    </select>
  </div>
  <div id="schemes-container">
    <div class="loading"><div class="spinner"></div> Loading schemes from database...</div>
  </div>
</div>

<!-- ╔══════════ PAGE: FACILITIES ══════════╗ -->
<div class="page" id="page-facilities">
  <div class="section-header">
    <div class="section-title">📍 ABDM Facility Registry</div>
    <div style="display:flex;gap:8px;align-items:center">
      <select class="lang-select" id="fac-state">
        <option value="">All States</option>
        <option value="MH">Maharashtra</option>
        <option value="TN">Tamil Nadu</option>
        <option value="UP">Uttar Pradesh</option>
        <option value="DL">Delhi</option>
      </select>
      <select class="lang-select" id="fac-type">
        <option value="">All Types</option>
        <option value="PHC">PHC</option>
        <option value="CHC">CHC</option>
        <option value="DH">District Hospital</option>
        <option value="SC">Sub Centre</option>
      </select>
      <button class="btn btn-primary" onclick="loadFacilities()">Filter</button>
    </div>
  </div>

  <div class="card" style="margin-bottom:16px">
    <div class="card-title">Find Nearest (GPS Demo)</div>
    <div style="display:flex;gap:10px;align-items:center;flex-wrap:wrap">
      <div style="font-size:13px;color:var(--muted)">Lat:</div>
      <input id="fac-lat" value="19.076" type="number" step="0.001"
        class="lang-select" style="width:110px">
      <div style="font-size:13px;color:var(--muted)">Lng:</div>
      <input id="fac-lng" value="72.877" type="number" step="0.001"
        class="lang-select" style="width:110px">
      <div style="font-size:13px;color:var(--muted)">Radius (km):</div>
      <input id="fac-radius" value="50" type="number"
        class="lang-select" style="width:80px">
      <button class="btn btn-primary" onclick="findNearest()">📍 Find Nearest</button>
    </div>
  </div>

  <div id="facilities-container">
    <div class="loading"><div class="spinner"></div> Loading facilities...</div>
  </div>
</div>

<!-- ╔══════════ PAGE: HEALTH ══════════╗ -->
<div class="page" id="page-health">
  <div class="section-header">
    <div class="section-title">⚙️ System Health Monitor</div>
    <button class="btn btn-outline" onclick="checkHealth()">🔄 Refresh</button>
  </div>

  <div class="grid-3">
    <div class="card">
      <div class="card-title">Backend Services</div>
      <div id="health-services">
        <div class="loading"><div class="spinner"></div></div>
      </div>
    </div>
    <div class="card">
      <div class="card-title">AI Models</div>
      <div id="health-models">
        <div class="loading"><div class="spinner"></div></div>
      </div>
    </div>
    <div class="card">
      <div class="card-title">ABDM Connection</div>
      <div id="health-abdm">
        <div class="loading"><div class="spinner"></div></div>
      </div>
    </div>
  </div>

  <div class="card">
    <div class="card-title">Raw Health Response</div>
    <pre id="health-raw" style="font-family:'JetBrains Mono',monospace;font-size:11px;color:var(--muted);overflow:auto;max-height:300px">—</pre>
  </div>

  <div class="card" style="margin-top:16px">
    <div class="card-title">Connection Info — Share This With Your Friend</div>
    <div style="background:var(--surface2);border-radius:10px;padding:16px;font-family:'JetBrains Mono',monospace;font-size:13px">
      <div style="color:var(--muted);margin-bottom:8px"># Backend API URL (on same WiFi)</div>
      <div id="connection-url" style="color:var(--accent)">Loading...</div>
      <div style="color:var(--muted);margin-top:12px;margin-bottom:8px"># Swagger docs</div>
      <div id="swagger-url" style="color:var(--green)">Loading...</div>
      <div style="color:var(--muted);margin-top:12px;margin-bottom:8px"># Flutter app setting (swasthya_api_service.dart line 15)</div>
      <div id="flutter-setting" style="color:var(--orange)">Loading...</div>
    </div>
  </div>
</div>

<script>
// ── State ──────────────────────────────────────────────────────────────────
const BASE = window.location.origin;  // auto-detects IP or localhost
let allSchemes = [];
let allFacilities = [];
let schemeChart = null, langChart = null;

// ── Page navigation ────────────────────────────────────────────────────────
function showPage(name) {
  document.querySelectorAll('.page').forEach(p => p.classList.remove('active'));
  document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
  document.getElementById('page-' + name).classList.add('active');
  event.target.classList.add('active');
}

// ── Clock ──────────────────────────────────────────────────────────────────
function updateClock() {
  document.getElementById('live-time').textContent = new Date().toLocaleTimeString('en-IN');
}
setInterval(updateClock, 1000); updateClock();

// ── Health Check ───────────────────────────────────────────────────────────
async function checkHealth() {
  try {
    const r = await fetch(BASE + '/health');
    const d = await r.json();

    document.getElementById('server-status').textContent = d.status === 'ok' ? '● System Live' : '⚠ Degraded';
    document.getElementById('server-status').style.color = d.status === 'ok' ? 'var(--green)' : 'var(--orange)';
    document.getElementById('stat-status').textContent = d.status === 'ok' ? 'ONLINE' : 'DEGRADED';
    document.getElementById('stat-status').style.color = d.status === 'ok' ? 'var(--green)' : 'var(--orange)';
    document.getElementById('stat-url').textContent = d.public_url || BASE;

    document.getElementById('health-raw').textContent = JSON.stringify(d, null, 2);

    // Services
    const svcEl = document.getElementById('health-services');
    const services = d.services || {};
    svcEl.innerHTML = Object.entries(services).map(([k, v]) =>
      `<div class="health-row">
        <span style="font-size:13px">${k.replace(/_/g,' ')}</span>
        <div class="health-dot" style="background:${v ? 'var(--green)' : 'var(--red)'}"></div>
       </div>`
    ).join('');

    const modEl = document.getElementById('health-models');
    const models = d.models || {};
    modEl.innerHTML = Object.entries(models).map(([k, v]) =>
      `<div class="health-row">
        <span style="font-size:13px">${k.replace(/_/g,' ')}</span>
        <div class="health-dot" style="background:${v ? 'var(--green)' : 'var(--orange)'}"></div>
       </div>`
    ).join('') || '<div style="color:var(--muted);font-size:13px">Whisper: offline (optional)</div>';

    const abdmEl = document.getElementById('health-abdm');
    const abdm = d.abdm || {};
    abdmEl.innerHTML = Object.entries(abdm).map(([k, v]) =>
      `<div class="health-row">
        <span style="font-size:12px">${k.replace(/_/g,' ')}</span>
        <span style="font-size:12px;color:var(--accent)">${String(v)}</span>
       </div>`
    ).join('');

    // Connection info
    const ip = window.location.hostname;
    const port = window.location.port || '8000';
    document.getElementById('connection-url').textContent = `http://${ip}:${port}`;
    document.getElementById('swagger-url').textContent = `http://${ip}:${port}/docs`;
    document.getElementById('flutter-setting').textContent = `static const String _serverIp = '${ip}';`;
  } catch(e) {
    document.getElementById('server-status').textContent = '⚠ Offline';
    document.getElementById('server-status').style.color = 'var(--red)';
  }
}

// ── Load Schemes ───────────────────────────────────────────────────────────
async function loadSchemes() {
  try {
    const r = await fetch(BASE + '/api/v1/schemes/list');
    allSchemes = await r.json();
    document.getElementById('stat-schemes').textContent = allSchemes.length;
    renderSchemes();
    renderOverviewSchemes();
    renderCharts();
  } catch(e) {
    document.getElementById('schemes-container').innerHTML = '<div style="color:var(--red);font-size:13px">⚠ Could not load schemes: ' + e + '</div>';
  }
}

function renderSchemes() {
  const lang = document.getElementById('scheme-lang').value;
  const el = document.getElementById('schemes-container');
  if (!allSchemes.length) { el.innerHTML = '<div style="color:var(--muted)">No schemes loaded</div>'; return; }
  el.innerHTML = allSchemes.map((s, i) => schemeCardHTML(s, lang, i)).join('');
}

function schemeCardHTML(s, lang, i) {
  const name = s['name_' + lang] || s.name_en || s.id;
  const benefit = s['benefit_' + lang] || s.benefit_en || '';
  const steps = s['enrollment_steps_' + lang] || s.enrollment_steps_en || [];
  const docs = s.documents_required || [];
  const colors = { maternal:'blue', child:'green', nutrition:'orange', general:'purple' };
  const c = colors[s.scheme_type] || 'blue';
  return `<div class="scheme-card" onclick="toggleScheme(${i})">
    <div class="scheme-name">${name}</div>
    <div class="scheme-type"><span class="badge badge-${c}">${s.scheme_type || 'scheme'}</span>
      ${s.website ? `<a href="${s.website}" target="_blank" style="font-size:11px;color:var(--muted);margin-left:8px">🔗 Official site</a>` : ''}
    </div>
    <div class="scheme-benefit">${benefit}</div>
    <div class="scheme-detail" id="sd-${i}">
      ${docs.length ? `<div style="margin-bottom:10px">
        <div style="font-size:11px;font-weight:700;color:var(--muted);margin-bottom:6px;text-transform:uppercase">Documents Required</div>
        ${docs.map(d => `<div style="font-size:12px;display:flex;gap:6px;margin-bottom:3px"><span style="color:var(--green)">✓</span> ${d}</div>`).join('')}
      </div>` : ''}
      ${steps.length ? `<div>
        <div style="font-size:11px;font-weight:700;color:var(--muted);margin-bottom:6px;text-transform:uppercase">How to Enroll</div>
        <ol class="scheme-steps">${steps.map((st,j) =>
          `<li><div class="step-num">${j+1}</div><span>${st}</span></li>`).join('')}</ol>
      </div>` : ''}
    </div>
  </div>`;
}

function toggleScheme(i) {
  const d = document.getElementById('sd-' + i);
  d.classList.toggle('show');
}

function renderOverviewSchemes() {
  const el = document.getElementById('overview-schemes');
  if (!allSchemes.length) return;
  el.innerHTML = `<table>
    <thead><tr><th>ID</th><th>Name (EN)</th><th>Name (HI)</th><th>Type</th><th>Eligibility</th></tr></thead>
    <tbody>${allSchemes.map(s => {
      const rules = s.eligibility_rules ? Object.entries(s.eligibility_rules)
        .map(([k,v]) => `<span class="fac-tag">${k}=${v}</span>`).join(' ') : '—';
      return `<tr>
        <td><span class="mono" style="font-size:12px;color:var(--accent)">${s.id}</span></td>
        <td style="font-weight:600">${s.name_en}</td>
        <td style="color:var(--muted)">${s.name_hi || '—'}</td>
        <td><span class="badge badge-blue">${s.scheme_type||'—'}</span></td>
        <td>${rules}</td>
      </tr>`;
    }).join('')}</tbody>
  </table>`;
}

function renderCharts() {
  const types = {};
  allSchemes.forEach(s => { types[s.scheme_type || 'other'] = (types[s.scheme_type || 'other'] || 0) + 1; });
  const ctx1 = document.getElementById('schemeChart').getContext('2d');
  if (schemeChart) schemeChart.destroy();
  schemeChart = new Chart(ctx1, {
    type: 'doughnut',
    data: {
      labels: Object.keys(types),
      datasets: [{ data: Object.values(types), backgroundColor: ['#00d4ff','#22c55e','#f97316','#7c3aed'], borderWidth: 0 }]
    },
    options: { cutout: '65%', plugins: { legend: { position: 'right', labels: { color: '#94a3b8', font: { size: 12 } } } } }
  });
  const ctx2 = document.getElementById('langChart').getContext('2d');
  if (langChart) langChart.destroy();
  langChart = new Chart(ctx2, {
    type: 'bar',
    data: {
      labels: ['Hindi', 'Marathi', 'Tamil', 'English'],
      datasets: [{ label: 'Scheme Coverage', data: [8, 7, 5, 8], backgroundColor: ['#00d4ff','#7c3aed','#22c55e','#f97316'], borderRadius: 6, borderSkipped: false }]
    },
    options: {
      plugins: { legend: { display: false } },
      scales: {
        y: { beginAtZero: true, grid: { color: 'rgba(255,255,255,0.05)' }, ticks: { color: '#94a3b8' } },
        x: { grid: { display: false }, ticks: { color: '#94a3b8' } }
      }
    }
  });
}

// ── Load Facilities ────────────────────────────────────────────────────────
async function loadFacilities() {
  const stateFilter = document.getElementById('fac-state').value;
  const typeFilter = document.getElementById('fac-type').value;
  const el = document.getElementById('facilities-container');
  el.innerHTML = '<div class="loading"><div class="spinner"></div> Loading...</div>';
  try {
    // Use nearby Mumbai coords as default
    const r = await fetch(BASE + '/api/v1/facilities/nearest', {
      method: 'POST',
      headers: {'Content-Type':'application/json'},
      body: JSON.stringify({ latitude: 19.076, longitude: 72.877, language: 'en', radius_km: 5000,
        ...(typeFilter ? { facility_type: typeFilter } : {}) })
    });
    const d = await r.json();
    allFacilities = d.facilities || [];
    document.getElementById('stat-facilities').textContent = allFacilities.length + '+';
    renderFacilities(allFacilities);
  } catch(e) {
    el.innerHTML = '<div style="color:var(--red)">⚠ Error: ' + e + '</div>';
  }
}

function renderFacilities(facs) {
  const el = document.getElementById('facilities-container');
  if (!facs.length) { el.innerHTML = '<div style="color:var(--muted);font-size:13px">No facilities found in range.</div>'; return; }
  el.innerHTML = facs.map(f => {
    const svcs = (f.services || []).slice(0, 5).map(s => `<span class="fac-tag">${s}</span>`).join('');
    return `<div class="facility-card">
      <div class="fac-header">
        <div>
          <span class="badge badge-blue" style="margin-right:8px">${f.facility_type}</span>
          <span class="fac-name">${f.name}</span>
        </div>
        <div class="fac-dist">${f.distance_km} km</div>
      </div>
      <div class="fac-addr">📍 ${f.address} ${f.phone ? '| 📞 ' + f.phone : ''}</div>
      <div class="fac-tags">${svcs}</div>
    </div>`;
  }).join('');
}

async function findNearest() {
  const lat = parseFloat(document.getElementById('fac-lat').value);
  const lng = parseFloat(document.getElementById('fac-lng').value);
  const radius = parseFloat(document.getElementById('fac-radius').value);
  const el = document.getElementById('facilities-container');
  el.innerHTML = '<div class="loading"><div class="spinner"></div> Searching...</div>';
  try {
    const r = await fetch(BASE + '/api/v1/facilities/nearest', {
      method: 'POST',
      headers: {'Content-Type':'application/json'},
      body: JSON.stringify({ latitude: lat, longitude: lng, language: 'en', radius_km: radius })
    });
    const d = await r.json();
    renderFacilities(d.facilities || []);
  } catch(e) {
    el.innerHTML = '<div style="color:var(--red)">⚠ ' + e + '</div>';
  }
}

// ── Chatbot ────────────────────────────────────────────────────────────────
const chatPrompts = {
  en: {
    pregnant: "I see you are pregnant. You may be eligible for JSY (cash incentive), PMMVY (₹5000 maternity benefit), JSSK (free drugs + transport), and PMSMA (free ANC on 9th of each month). Which do you want to know more about?",
    hospital: "To find the nearest hospital, I need your approximate location. You can share your district name.",
    scheme: "Government health schemes I can help with: JSY, PMMVY, JSSK, PM-JAY, PMSMA, RBSK, Poshan Abhiyaan. Which one?",
    default: "I understand. Could you tell me more about your health concern? I can help with maternal health, child health, scheme eligibility, and hospital location."
  },
  hi: {
    pregnant: "मैं समझ गया कि आप गर्भवती हैं। आप JSY (नकद प्रोत्साहन), PMMVY (₹5000 मातृत्व लाभ), JSSK (मुफ़्त दवाएं + परिवहन) के लिए पात्र हो सकती हैं। कौन सी योजना के बारे में जानना चाहती हैं?",
    hospital: "नज़दीकी अस्पताल खोजने के लिए मुझे आपका जिला या स्थान बताएं।",
    scheme: "सरकारी स्वास्थ्य योजनाएं: JSY, PMMVY, JSSK, PM-JAY, PMSMA, RBSK, पोषण अभियान। कौन सी?",
    default: "मैं समझ गया। आप अपनी स्वास्थ्य समस्या बताइए — मैं योजनाएं, अस्पताल और जानकारी देने में मदद करूंगा।"
  },
  mr: {
    pregnant: "मला समजले की आपण गर्भवती आहात. आपण JSY (रोकड प्रोत्साहन), PMMVY (₹5000 प्रसूती लाभ), JSSK (मुफ्त औषधे + वाहतूक) साठी पात्र असू शकता.",
    hospital: "जवळचे रुग्णालय शोधण्यासाठी तुमचा जिल्हा सांगा.",
    scheme: "सरकारी आरोग्य योजना: JSY, PMMVY, JSSK, PM-JAY, PMSMA, RBSK, पोषण अभियान.",
    default: "मला सांगा तुमची आरोग्य समस्या — मी योजना, रुग्णालय आणि माहिती देईन."
  },
  ta: {
    pregnant: "நீங்கள் கர்ப்பமாக இருக்கிறீர்கள் என்று புரிகிறது. JSY, PMMVY (₹5000 மகப்பேறு நலம்), JSSK (இலவச மருந்துகள்) தகுதியுடையவராக இருக்கலாம்.",
    hospital: "அருகில் உள்ள மருத்துவமனை கண்டறிய உங்கள் மாவட்டம் சொல்லுங்கள்.",
    scheme: "அரசு சுகாதார திட்டங்கள்: JSY, PMMVY, JSSK, PM-JAY, PMSMA, RBSK, போஷன் அபியான்.",
    default: "உங்கள் சுகாதாரத் தேவையை சொல்லுங்கள் — திட்டங்கள், மருத்துவமனை கண்டறிய உதவுவேன்."
  }
};

function getLang() { return document.getElementById('chat-lang').value; }

document.getElementById('chat-lang').addEventListener('change', function() {
  const names = { en: 'English', hi: 'हिन्दी', mr: 'मराठी', ta: 'தமிழ்' };
  document.getElementById('chat-lang-display').textContent = names[this.value];
  addMsg('sys', '🌐 Language switched to ' + names[this.value]);
});

function addMsg(type, text) {
  const el = document.getElementById('chat-messages');
  const d = document.createElement('div');
  d.className = 'msg ' + type;
  d.innerHTML = text;
  el.appendChild(d);
  el.scrollTop = el.scrollHeight;
}

function sendChat() {
  const input = document.getElementById('chat-input');
  const text = input.value.trim();
  if (!text) return;
  addMsg('user', text);
  input.value = '';
  const lang = getLang();
  const lower = text.toLowerCase();

  // Simple NLP simulation
  setTimeout(() => {
    const prompts = chatPrompts[lang] || chatPrompts.en;
    let reply;
    if (/pregnant|garbhvati|garbhvat|karpam|गर्भ|गर्भवती|गर्भावस्था|கர்ப்ப/.test(lower)) {
      reply = prompts.pregnant;
    } else if (/hospital|aspatal|doctor|health|rugnalaya|மருத்துவ|अस्पताल|रुग्णालय/.test(lower)) {
      reply = prompts.hospital;
    } else if (/scheme|yojana|benefit|योजना|திட்ட/.test(lower)) {
      reply = prompts.scheme;
    } else {
      reply = prompts.default;
    }

    addMsg('ai', reply);

    // Trigger scheme matching for pregnant BPL users
    if (/pregnant|garbhvati|गर्भ/.test(lower)) {
      setTimeout(() => {
        addMsg('sys', '🔍 Auto-matching schemes based on your profile...');
        runSchemeMatcher(true, true);
      }, 800);
    }
  }, 600);
}

// ── Quick Scheme Matcher ────────────────────────────────────────────────────
async function runSchemeMatcher(pregnant = null, newborn = null) {
  const isPreg = pregnant !== null ? pregnant : document.getElementById('qm-pregnant').value === 'true';
  const isNew = newborn !== null ? newborn : document.getElementById('qm-newborn').value === 'true';
  const income = document.getElementById('qm-income').value;
  const age = parseInt(document.getElementById('qm-age').value) || 28;
  const el = document.getElementById('qm-results');
  el.innerHTML = '<div class="loading"><div class="spinner"></div> Matching schemes...</div>';

  try {
    const r = await fetch(BASE + '/api/v1/schemes/match', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        pregnant: isPreg,
        is_pregnant: isPreg,
        has_newborn: isNew,
        income_category: income,
        age: age,
        weeks_gestation: isPreg ? 20 : 0,
        language: getLang(),
        state: 'MH'
      })
    });
    const d = await r.json();
    const schemes = d.schemes || [];
    if (!schemes.length) {
      el.innerHTML = '<div style="color:var(--muted);font-size:13px;padding:12px">No matching schemes found for this profile.</div>';
      return;
    }
    el.innerHTML = `<div style="font-size:12px;color:var(--green);margin-bottom:8px;font-weight:700">✅ ${schemes.length} scheme(s) matched</div>` +
      schemes.map(s => `<div class="scheme-card" style="margin-bottom:8px">
        <div class="scheme-name" style="font-size:14px">${s.name_local || s.name}</div>
        <div class="scheme-benefit" style="font-size:12px;margin-top:4px">${s.eligibility_reason}</div>
        <div style="margin-top:6px"><span class="badge badge-${s.priority === 'HIGH' ? 'red':'yellow'}">${s.priority}</span></div>
      </div>`).join('');

    if (pregnant !== null) {
      addMsg('sys', `✅ Found ${schemes.length} government schemes for you: ` + schemes.map(s => s.name_local || s.name).join(', '));
    }
  } catch(e) {
    el.innerHTML = `<div style="color:var(--red);font-size:13px">⚠ Error: ${e}<br><small>Make sure the backend is running at ${BASE}</small></div>`;
  }
}

// ── AEGIS Scenarios ────────────────────────────────────────────────────────
const SCENARIOS = [
  {
    title: "Cardiac Arrest",
    caller: "+91-98765-43210",
    priority: "P1",
    unit: "ALS + Defibrillator",
    color: "red",
    meta: "Adult male, Mumbai • Active call",
    timeline: [
      { type: "caller", icon: "📞", label: "Caller", text: "My husband collapsed! He's not breathing, no pulse, he just fell!", time: "0:00" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "I'm sending help right now. Is he flat on his back? — <strong>ALS unit dispatched simultaneously</strong>", time: "0:03" },
      { type: "sys", icon: "⚡", label: "System", text: "Condition: Cardiac Arrest | Urgency: P1 | Unit: ALS | Hospital pre-alert sent to KEM Hospital", time: "0:04" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "Place one hand on the center of his chest. Push down hard and fast — 30 times. I'll count with you: 1...2...3...4...", time: "0:08" },
      { type: "sys", icon: "✅", label: "Dispatch", text: "ALS Unit #3 en route. ETA: 3 min 42 sec. Live GPS to paramedic. ER pre-alert: Cardiac arrest, CPR in progress, AED required.", time: "0:12" },
    ]
  },
  {
    title: "Stroke — FAST+",
    caller: "+91-87654-32109",
    priority: "P1",
    unit: "CCP + Stroke Protocol",
    color: "red",
    meta: "Adult female, Pune • Active call",
    timeline: [
      { type: "caller", icon: "📞", label: "Caller", text: "My wife's face is drooping on one side, her arm is weak, she can't talk properly!", time: "0:00" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "I'm sending a stroke team. What time did this start? This is very important for treatment.", time: "0:02" },
      { type: "sys", icon: "⚡", label: "System", text: "FAST Positive: Face droop + Arm weakness + Speech deficit → Ischemic Stroke | P1 CCP + Stroke Center pre-alert", time: "0:03" },
      { type: "caller", icon: "📞", label: "Caller", text: "About 20 minutes ago — she was fine and then this happened!", time: "0:04" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "Perfect — 20 minutes is within the treatment window. Lay her on her side if she vomits. Do NOT give food or water. Help is 6 minutes away. I'm staying on the line.", time: "0:05" },
    ]
  },
  {
    title: "Severe Asthma",
    caller: "+91-76543-21098",
    priority: "P1",
    unit: "ALS + Nebulizer",
    color: "orange",
    meta: "Adult, Chennai • Active call",
    timeline: [
      { type: "caller", icon: "📞", label: "Caller", text: "I can't breathe! My inhaler isn't working, I'm wheezing so bad, please help!", time: "0:00" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "Help is coming. Sit upright, lean slightly forward with hands on your knees. Do you have your inhaler nearby?", time: "0:02" },
      { type: "sys", icon: "⚡", label: "System", text: "Condition: Status Asthmaticus | P1 | ALS with nebulizer dispatched | ETA 5 min", time: "0:03" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "Use your inhaler again — 2 puffs. Do not lie flat. Breathe in slowly through pursed lips. Breathe out gently.", time: "0:05" },
    ]
  },
  {
    title: "Emergency Home Delivery",
    caller: "+91-65432-10987",
    priority: "P2",
    unit: "Obstetric BLS",
    color: "orange",
    meta: "Pregnant female, Nashik • Active call",
    timeline: [
      { type: "caller", icon: "📞", label: "Caller (husband)", text: "My wife is pushing! The baby is coming right now, we won't make it to hospital!", time: "0:00" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "I'll guide you through this. Have her lie on her back with knees bent, on clean towels if possible. Is she pushing?", time: "0:02" },
      { type: "sys", icon: "⚡", label: "System", text: "Condition: Precipitous labor, imminent delivery | P2 Obstetric BLS dispatched", time: "0:03" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "When the baby's head appears — DO NOT pull. Support it gently with clean hands. Warm towels ready. After the head, support the shoulders. The baby may cry immediately.", time: "0:05" },
    ]
  },
  {
    title: "Hindi Caller",
    caller: "+91-54321-09876",
    priority: "P2",
    unit: "BLS",
    color: "blue",
    meta: "Adult, Delhi • Hindi detected",
    timeline: [
      { type: "caller", icon: "📞", label: "Caller", text: "मुझे बहुत दर्द हो रहा है, पेट में! कृपया मदद करें!", time: "0:00" },
      { type: "sys", icon: "⚡", label: "System", text: "Language detected: Hindi (hi-IN) | Switching to Hindi response mode", time: "0:01" },
      { type: "ai", icon: "🤖", label: "AEGIS AI (Hindi)", text: "मैं मदद भेज रहा हूं। दर्द कब से है? क्या आपको बुखार भी है?", time: "0:02" },
      { type: "caller", icon: "📞", label: "Caller", text: "एक घंटे से है, बुखार 102 है, उल्टी भी हो रही है।", time: "0:04" },
      { type: "sys", icon: "⚡", label: "System", text: "Abdominal pain + fever 102°F + vomiting → Possible appendicitis/peritonitis | P2 BLS dispatched", time: "0:05" },
      { type: "ai", icon: "🤖", label: "AEGIS AI (Hindi)", text: "ठीक है। लेट जाइए और कुछ मत खाइए-पीजिए। मदद 8 मिनट में आ रही है। मैं आपके साथ हूं।", time: "0:06" },
    ]
  },
  {
    title: "Child Caller",
    caller: "+91-43210-98765",
    priority: "P1",
    unit: "ALS",
    color: "red",
    meta: "Child caller, Bengaluru • Simplified mode",
    timeline: [
      { type: "caller", icon: "👶", label: "Child Caller", text: "My mommy fell down and she won't wake up... (crying)", time: "0:00" },
      { type: "sys", icon: "⚡", label: "System", text: "Child voice detected → Simplified language mode activated | Adult unresponsive | P1", time: "0:01" },
      { type: "ai", icon: "🤖", label: "AEGIS AI (Child mode)", text: "You are very brave and doing the right thing. Help is coming. How old are you? Can you see your home address anywhere on a paper near you?", time: "0:02" },
      { type: "caller", icon: "👶", label: "Child Caller", text: "I am 8. The paper says 14 Maple Street...", time: "0:04" },
      { type: "sys", icon: "⚡", label: "System", text: "Address confirmed: 14 Maple Street | ALS dispatched | Nearest unit ETA 4 min", time: "0:05" },
      { type: "ai", icon: "🤖", label: "AEGIS AI", text: "You are doing great! Go open the front door so the helpers can come in. Then come back to mommy. Put your hand on her tummy — is it going up and down?", time: "0:06" },
    ]
  }
];

let activeScenario = -1;

function runScenario(i) {
  // Deselect all
  document.querySelectorAll('.scenario-btn').forEach(b => b.classList.remove('active'));
  document.getElementById('sc-' + i).classList.add('active');

  activeScenario = i;
  const sc = SCENARIOS[i];
  const panel = document.getElementById('dispatch-panel');
  panel.classList.add('show');

  document.getElementById('dispatch-title').textContent = `Call: ${sc.title}`;
  document.getElementById('dispatch-meta').textContent = sc.meta;
  document.getElementById('dispatch-priority').textContent = sc.priority;
  document.getElementById('dispatch-unit').textContent = sc.unit;
  document.getElementById('dispatch-priority').className = 'badge badge-' + sc.color;

  const callIcon = document.getElementById('call-icon');
  callIcon.textContent = '📞';
  callIcon.className = 'call-icon ' + (sc.priority === 'P1' ? 'p1' : '');

  // Build timeline
  const tl = document.getElementById('timeline');
  tl.innerHTML = sc.timeline.map(item => `
    <div class="timeline-item">
      <div class="tl-dot ${item.type}">${item.icon}</div>
      <div class="tl-content">
        <div class="tl-label">${item.label}</div>
        <div class="tl-text">${item.text}</div>
        <div class="tl-time">T+${item.time}</div>
      </div>
    </div>
  `).join('');
}

// ── Init ───────────────────────────────────────────────────────────────────
(async function init() {
  checkHealth();
  loadSchemes();
  loadFacilities();
})();
</script>
</body>
</html>
"""

@router.get("/")
async def get_dashboard():
    """Full AEGIS + Swasthya Saathi live intelligence dashboard."""
    return HTMLResponse(content=DASHBOARD_HTML)
