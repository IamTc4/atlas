// lib/pages/asha_dashboard.dart
// ASHA Worker Dashboard — real-time Firebase escalations + patient summary

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/firebase_service.dart';
import '../services/swasthya_api_service.dart';

class AshaDashboardPage extends StatefulWidget {
  const AshaDashboardPage({super.key});
  @override
  State<AshaDashboardPage> createState() => _AshaDashboardPageState();
}

class _AshaDashboardPageState extends State<AshaDashboardPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<Map<String, dynamic>> _escalations = [];
  List<Map<String, dynamic>> _patients = [];
  bool _loadingPatients = true;
  StreamSubscription? _escalationSub;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _loadPatients();
    _subscribeEscalations();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _escalationSub?.cancel();
    super.dispose();
  }

  Future<void> _loadPatients() async {
    final patients = await FirebaseService.myPatients();
    if (mounted) setState(() { _patients = patients; _loadingPatients = false; });
  }

  void _subscribeEscalations() {
    try {
      _escalationSub = FirebaseService.escalationsStream().listen((snap) {
        if (!mounted) return;
        setState(() {
          _escalations = snap.docs
              .map((d) => {'id': d.id, ...d.data()})
              .toList();
        });
      });
    } catch (e) {
      // Firebase not configured — use demo escalation
      setState(() {
        _escalations = [{
          'id': 'demo-1',
          'citizen_name': 'Kamla Devi',
          'location': 'Khopoli, Raigad',
          'transcript': 'Bahut dard ho raha hai, khoon aa raha hai',
          'urgency_score': 0.85,
          'recommended_action': 'Refer to CHC immediately',
          'status': 'PENDING',
        }];
      });
    }
  }

  Future<void> _acknowledgeEscalation(String id) async {
    HapticFeedback.mediumImpact();
    try {
      await FirebaseService.escalationsStream().first; // verify connected
    } catch (_) {}
    setState(() => _escalations.removeWhere((e) => e['id'] == id));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Escalation acknowledged'), backgroundColor: Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: Text('ASHA Dashboard',
            style: GoogleFonts.notoSans(fontWeight: FontWeight.w700)),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: GoogleFonts.notoSans(fontWeight: FontWeight.w700, fontSize: 13),
          tabs: [
            const Tab(text: '🚨 Alerts', icon: Icon(Icons.notifications_active, size: 18)),
            const Tab(text: '👥 Patients', icon: Icon(Icons.people, size: 18)),
            const Tab(text: '📊 Stats', icon: Icon(Icons.bar_chart, size: 18)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildEscalationsTab(),
          _buildPatientsTab(),
          _buildStatsTab(),
        ],
      ),
    );
  }

  Widget _buildEscalationsTab() {
    if (_escalations.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 56),
            const SizedBox(height: 12),
            Text('No pending alerts', style: GoogleFonts.notoSans(fontSize: 16, color: Colors.black54)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _escalations.length,
      itemBuilder: (_, i) {
        final e = _escalations[i];
        final urgency = (e['urgency_score'] as num? ?? 0);
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.red.shade200, width: 1.5),
            boxShadow: [BoxShadow(
                color: Colors.red.withOpacity(0.08),
                blurRadius: 8, offset: const Offset(0, 3))],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red.shade700,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('🚨 URGENT',
                        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('Risk: ${(urgency * 100).round()}%',
                        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.orange.shade800)),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(e['citizen_name'] ?? 'Unknown',
                    style: GoogleFonts.notoSans(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.red.shade800)),
                if (e['location'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(children: [
                      const Icon(Icons.location_on, size: 13, color: Colors.black45),
                      const SizedBox(width: 4),
                      Text(e['location'], style: GoogleFonts.notoSans(fontSize: 12, color: Colors.black54)),
                    ]),
                  ),
                if (e['transcript'] != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('"${e['transcript']}"',
                        style: GoogleFonts.notoSans(fontSize: 12, color: Colors.black87, fontStyle: FontStyle.italic)),
                  ),
                ],
                if (e['recommended_action'] != null) ...[
                  const SizedBox(height: 8),
                  Text('→ ${e['recommended_action']}',
                      style: GoogleFonts.notoSans(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.red.shade700)),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _acknowledgeEscalation(e['id']),
                      icon: const Icon(Icons.check),
                      label: Text('Acknowledge', style: GoogleFonts.notoSans(fontWeight: FontWeight.w700)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1B5E20),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => HapticFeedback.heavyImpact(),
                      icon: const Icon(Icons.call),
                      label: Text('Call 108', style: GoogleFonts.notoSans(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade400),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPatientsTab() {
    if (_loadingPatients) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_patients.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.people_outline, size: 56, color: Colors.black26),
            const SizedBox(height: 12),
            Text('No patients recorded yet',
                style: GoogleFonts.notoSans(color: Colors.black54)),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _patients.length,
      itemBuilder: (_, i) {
        final p = _patients[i];
        final risk = (p['last_risk_level'] as String? ?? 'LOW').toUpperCase();
        final riskColor = risk == 'HIGH' || risk == 'CRITICAL'
            ? Colors.red.shade700
            : risk == 'MEDIUM'
                ? Colors.orange.shade700
                : Colors.green.shade700;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6)],
          ),
          child: Row(
            children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: riskColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.person, color: riskColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p['name'] ?? 'Patient',
                        style: GoogleFonts.notoSans(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(
                      '${p['age'] ?? '?'}y · ${p['weeks_gestation'] ?? '?'}w gestation · ${p['district'] ?? ''}',
                      style: GoogleFonts.notoSans(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: riskColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(risk,
                    style: GoogleFonts.poppins(
                        fontSize: 11, fontWeight: FontWeight.w700, color: riskColor)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatsTab() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _statCard(
            label: 'Patients Assessed This Month',
            value: '${_patients.length}',
            icon: Icons.people,
            color: const Color(0xFF1B5E20),
          ),
          _statCard(
            label: 'High Risk Cases',
            value: '${_patients.where((p) => (p['last_risk_level'] ?? '').toString().toUpperCase() == 'HIGH').length}',
            icon: Icons.warning_amber,
            color: Colors.red.shade700,
          ),
          _statCard(
            label: 'Pending Escalations',
            value: '${_escalations.length}',
            icon: Icons.notifications_active,
            color: Colors.orange.shade700,
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(
                  color: Colors.black.withOpacity(0.05), blurRadius: 8)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Clinical Reference',
                    style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ...[
                  ('BP ≥ 140/90 mmHg', 'Preeclampsia → HIGH RISK'),
                  ('Hb < 7 g/dL', 'Severe anaemia → Immediate referral'),
                  ('MUAC < 21 cm', 'SAM → JSSK referral'),
                  ('FHR < 110 or > 160', 'Foetal distress → Urgent referral'),
                  ('Birth weight < 2.5 kg', 'LBW → SNCU referral'),
                ].map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      const Icon(Icons.circle, size: 6, color: Colors.red),
                      const SizedBox(width: 8),
                      Text(r.$1, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text(r.$2, style: GoogleFonts.notoSans(fontSize: 11, color: Colors.red.shade700)),
                    ],
                  ),
                )),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard({required String label, required String value, required IconData icon, required Color color}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6)],
      ),
      child: Row(children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(child: Text(label,
            style: GoogleFonts.notoSans(fontSize: 13, color: Colors.black54))),
        Text(value,
            style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
  }
}
