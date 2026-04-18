// // lib/pages/swasthya_home.dart
// // Swasthya Saathi — Main Home Screen
// // Two modes: Citizen (PS11) + ANM Worker (PS9)

// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:google_fonts/google_fonts.dart';
// import 'package:http/http.dart' as http;
// import '../services/swasthya_api_service.dart';
// import 'citizen_flow.dart';
// import 'worker_flow.dart';
// import 'sign_in.dart';

// // Global language state
// String swasthyaLanguage = 'hi';

// class SwasthyaHomePage extends StatefulWidget {
//   const SwasthyaHomePage({super.key});
//   @override
//   State<SwasthyaHomePage> createState() => _SwasthyaHomePageState();
// }

// class _SwasthyaHomePageState extends State<SwasthyaHomePage>
//     with TickerProviderStateMixin {
//   late AnimationController _pulseCtrl;
//   late Animation<double> _pulse;

//   static const Map<String, Map<String, String>> _strings = {
//     'hi': {
//       'title': 'स्वास्थ्य साथी',
//       'sub': 'आपका स्वास्थ्य, हमारी जिम्मेदारी',
//       'citizen': 'नागरिक मोड',
//       'citizen_desc': 'सरकारी स्वास्थ्य योजनाएं जानें\nनज़दीकी अस्पताल ढूंढें\nआवाज़ में बात करें',
//       'worker': 'ANM वर्कर मोड',
//       'worker_desc': 'गर्भवती महिला का मूल्यांकन\nजोखिम पहचानें • रेफरल स्लिप बनाएं',
//       'lang_label': 'भाषा:',
//       'emergency': '🚨 आपातकाल — 108 डायल करें',
//       'schemes': 'सरकारी\nयोजनाएं',
//       'hospitals': 'अस्पताल\nलोकेशन',
//       'rules': 'जोखिम\nनियम',
//     },
//     'mr': {
//       'title': 'स्वास्थ्य साथी',
//       'sub': 'तुमचे आरोग्य, आमची जबाबदारी',
//       'citizen': 'नागरिक मोड',
//       'citizen_desc': 'सरकारी आरोग्य योजना जाणा\nजवळचे रुग्णालय शोधा\nआवाजात बोला',
//       'worker': 'ANM वर्कर मोड',
//       'worker_desc': 'गर्भवती महिलेचे मूल्यांकन\nधोका ओळखा • रेफरल स्लिप बनवा',
//       'lang_label': 'भाषा:',
//       'emergency': '🚨 आपत्कालीन — 108 डायल करा',
//       'schemes': 'सरकारी\nयोजना',
//       'hospitals': 'रुग्णालय\nठिकाण',
//       'rules': 'धोका\nनियम',
//     },
//     'ta': {
//       'title': 'சுகாதார நண்பன்',
//       'sub': 'உங்கள் ஆரோக்கியம், எங்கள் பொறுப்பு',
//       'citizen': 'குடிமகன் முறை',
//       'citizen_desc': 'அரசு திட்டங்கள் அறிக\nமருத்துவமனை கண்டறிக\nகுரலில் பேசுக',
//       'worker': 'ANM பணியாளர் முறை',
//       'worker_desc': 'கர்ப்பிணி மதிப்பீடு • அபாயம் கண்டறி',
//       'lang_label': 'மொழி:',
//       'emergency': '🚨 அவசரநிலை — 108',
//       'schemes': 'அரசு\nதிட்டங்கள்',
//       'hospitals': 'மருத்துவமனை\nதகவல்',
//       'rules': 'அபாயம்\nவிதிகள்',
//     },
//     'en': {
//       'title': 'Swasthya Saathi',
//       'sub': 'Your health, our responsibility',
//       'citizen': 'Citizen Mode',
//       'citizen_desc': 'Discover govt health schemes\nFind nearest hospital\nSpeak in your language',
//       'worker': 'ANM Worker Mode',
//       'worker_desc': 'Assess patient vitals\nDetect risk • Generate referral',
//       'lang_label': 'Language:',
//       'emergency': '🚨 Emergency — Dial 108',
//       'schemes': 'Govt\nSchemes',
//       'hospitals': 'Hospital\nLocator',
//       'rules': 'Risk\nRules',
//     },
//   };

//   String get _lang => swasthyaLanguage;
//   String _t(String key) => _strings[_lang]?[key] ?? _strings['en']![key]!;

//   @override
//   void initState() {
//     super.initState();
//     _pulseCtrl = AnimationController(
//       duration: const Duration(milliseconds: 1800),
//       vsync: this,
//     )..repeat(reverse: true);
//     _pulse = Tween<double>(begin: 1.0, end: 1.04).animate(
//       CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
//     );
//   }

//   @override
//   void dispose() {
//     _pulseCtrl.dispose();
//     super.dispose();
//   }

//   Widget _langChip(String code, String label) {
//     final sel = _lang == code;
//     return GestureDetector(
//       onTap: () {
//         HapticFeedback.selectionClick();
//         setState(() => swasthyaLanguage = code);
//       },
//       child: AnimatedContainer(
//         duration: const Duration(milliseconds: 200),
//         margin: const EdgeInsets.only(right: 8),
//         padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
//         decoration: BoxDecoration(
//           color: sel ? const Color(0xFF1B5E20) : Colors.white,
//           borderRadius: BorderRadius.circular(20),
//           border: Border.all(
//               color: sel ? const Color(0xFF1B5E20) : Colors.grey.shade300),
//           boxShadow: sel
//               ? [BoxShadow(color: const Color(0xFF1B5E20).withOpacity(0.3), blurRadius: 8)]
//               : [],
//         ),
//         child: Text(label,
//             style: GoogleFonts.notoSans(
//               fontSize: 13,
//               fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
//               color: sel ? Colors.white : Colors.black87,
//             )),
//       ),
//     );
//   }

//   Widget _modeCard({
//     required String title,
//     required String description,
//     required IconData icon,
//     required List<Color> gradient,
//     required VoidCallback onTap,
//     bool pulsing = false,
//   }) {
//     Widget card = GestureDetector(
//       onTap: () {
//         HapticFeedback.mediumImpact();
//         onTap();
//       },
//       child: Container(
//         width: double.infinity,
//         padding: const EdgeInsets.all(22),
//         decoration: BoxDecoration(
//           gradient: LinearGradient(
//             colors: gradient,
//             begin: Alignment.topLeft,
//             end: Alignment.bottomRight,
//           ),
//           borderRadius: BorderRadius.circular(24),
//           boxShadow: [
//             BoxShadow(
//               color: gradient.first.withOpacity(0.4),
//               blurRadius: 20,
//               offset: const Offset(0, 8),
//             )
//           ],
//         ),
//         child: Row(
//           crossAxisAlignment: CrossAxisAlignment.center,
//           children: [
//             Container(
//               width: 68,
//               height: 68,
//               decoration: BoxDecoration(
//                 color: Colors.white.withOpacity(0.2),
//                 borderRadius: BorderRadius.circular(18),
//               ),
//               child: Icon(icon, color: Colors.white, size: 36),
//             ),
//             const SizedBox(width: 18),
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(title,
//                       style: GoogleFonts.notoSans(
//                           fontSize: 18,
//                           fontWeight: FontWeight.w800,
//                           color: Colors.white)),
//                   const SizedBox(height: 6),
//                   Text(description,
//                       style: GoogleFonts.notoSans(
//                           fontSize: 12,
//                           color: Colors.white.withOpacity(0.88),
//                           height: 1.6)),
//                 ],
//               ),
//             ),
//             const Icon(Icons.arrow_forward_ios,
//                 color: Colors.white70, size: 20),
//           ],
//         ),
//       ),
//     );

//     if (pulsing) {
//       return AnimatedBuilder(
//         animation: _pulse,
//         builder: (_, __) => Transform.scale(scale: _pulse.value, child: card),
//       );
//     }
//     return card;
//   }

//   Widget _statTile(String value, String label, IconData icon) {
//     return Expanded(
//       child: Container(
//         padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(16),
//           boxShadow: [
//             BoxShadow(
//                 color: Colors.black.withOpacity(0.05),
//                 blurRadius: 8,
//                 offset: const Offset(0, 4))
//           ],
//         ),
//         child: Column(
//           children: [
//             Icon(icon, color: const Color(0xFF2E7D32), size: 22),
//             const SizedBox(height: 6),
//             Text(value,
//                 style: GoogleFonts.poppins(
//                     fontSize: 20,
//                     fontWeight: FontWeight.w700,
//                     color: Colors.black87)),
//             const SizedBox(height: 2),
//             Text(label,
//                 textAlign: TextAlign.center,
//                 style: GoogleFonts.notoSans(
//                     fontSize: 10, color: Colors.black54, height: 1.3)),
//           ],
//         ),
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: const Color(0xFFF1F8E9),
//       body: SafeArea(
//         child: Column(
//           children: [
//             // ── Header ────────────────────────────────────────────────────
//             Container(
//               padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
//               decoration: const BoxDecoration(
//                 gradient: LinearGradient(
//                   colors: [Color(0xFF1B5E20), Color(0xFF388E3C)],
//                   begin: Alignment.topLeft,
//                   end: Alignment.bottomRight,
//                 ),
//               ),
//               child: Row(
//                 children: [
//                   Container(
//                     width: 46,
//                     height: 46,
//                     decoration: BoxDecoration(
//                       color: Colors.white,
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                     child: const Icon(Icons.medical_services_rounded,
//                         color: Color(0xFF1B5E20), size: 28),
//                   ),
//                   const SizedBox(width: 14),
//                   Expanded(
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Text(_t('title'),
//                             style: GoogleFonts.notoSans(
//                                 fontSize: 20,
//                                 fontWeight: FontWeight.w800,
//                                 color: Colors.white)),
//                         Text(_t('sub'),
//                             style: GoogleFonts.notoSans(
//                                 fontSize: 11, color: Colors.white70)),
//                       ],
//                     ),
//                   ),
//                   IconButton(
//                     onPressed: () => Navigator.pushReplacement(
//                       context,
//                       MaterialPageRoute(builder: (_) => const SignInPage()),
//                     ),
//                     icon: const Icon(Icons.logout, color: Colors.white70, size: 22),
//                     tooltip: 'Logout',
//                   ),
//                 ],
//               ),
//             ),

//             // ── Scrollable body ────────────────────────────────────────────
//             Expanded(
//               child: SingleChildScrollView(
//                 physics: const BouncingScrollPhysics(),
//                 padding: const EdgeInsets.all(20),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     // Language chips
//                     Row(
//                       children: [
//                         Text(_t('lang_label'),
//                             style: GoogleFonts.notoSans(
//                                 fontSize: 13, color: Colors.black54)),
//                         const SizedBox(width: 8),
//                         _langChip('hi', 'हिंदी'),
//                         _langChip('mr', 'मराठी'),
//                         _langChip('ta', 'தமிழ்'),
//                         _langChip('en', 'Eng'),
//                       ],
//                     ),

//                     const SizedBox(height: 22),

//                     // ═══ Citizen Mode (PS11) card ═══════════════════════
//                     _modeCard(
//                       title: _t('citizen'),
//                       description: _t('citizen_desc'),
//                       icon: Icons.people_alt_outlined,
//                       gradient: [const Color(0xFF0277BD), const Color(0xFF0288D1)],
//                       pulsing: true,
//                       onTap: () => Navigator.push(
//                         context,
//                         MaterialPageRoute(
//                           builder: (_) => CitizenFlowPage(language: swasthyaLanguage),
//                         ),
//                       ),
//                     ),

//                     const SizedBox(height: 14),

//                     // ═══ Worker Mode (PS9) card ═══════════════════════
//                     _modeCard(
//                       title: _t('worker'),
//                       description: _t('worker_desc'),
//                       icon: Icons.local_hospital_outlined,
//                       gradient: [const Color(0xFFB71C1C), const Color(0xFFD32F2F)],
//                       onTap: () => Navigator.push(
//                         context,
//                         MaterialPageRoute(
//                           builder: (_) => WorkerFlowPage(language: swasthyaLanguage),
//                         ),
//                       ),
//                     ),

//                     const SizedBox(height: 22),

//                     // Quick stats
//                     Row(
//                       children: [
//                         _statTile('8', _t('schemes'), Icons.policy_outlined),
//                         const SizedBox(width: 12),
//                         _statTile('27+', _t('hospitals'), Icons.local_hospital_outlined),
//                         const SizedBox(width: 12),
//                         _statTile('5', _t('rules'), Icons.warning_amber_outlined),
//                       ],
//                     ),

//                     const SizedBox(height: 20),

//                     // Emergency banner
//                     GestureDetector(
//                       onTap: () => HapticFeedback.heavyImpact(),
//                       child: Container(
//                         width: double.infinity,
//                         padding: const EdgeInsets.symmetric(
//                             horizontal: 20, vertical: 14),
//                         decoration: BoxDecoration(
//                           color: const Color(0xFFFFEBEE),
//                           borderRadius: BorderRadius.circular(16),
//                           border: Border.all(
//                               color: const Color(0xFFC62828), width: 1.5),
//                         ),
//                         child: Row(
//                           mainAxisAlignment: MainAxisAlignment.center,
//                           children: [
//                             const Icon(Icons.emergency,
//                                 color: Color(0xFFC62828), size: 22),
//                             const SizedBox(width: 10),
//                             Text(_t('emergency'),
//                                 style: GoogleFonts.notoSans(
//                                     fontSize: 15,
//                                     fontWeight: FontWeight.w700,
//                                     color: const Color(0xFFC62828))),
//                           ],
//                         ),
//                       ),
//                     ),

//                     const SizedBox(height: 16),

//                     // Backend connection status
//                     const _BackendStatusWidget(),
//                   ],
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// // ─── Backend connection status ───────────────────────────────────────────────
// class _BackendStatusWidget extends StatefulWidget {
//   const _BackendStatusWidget();
//   @override
//   State<_BackendStatusWidget> createState() => _BackendStatusWidgetState();
// }

// class _BackendStatusWidgetState extends State<_BackendStatusWidget> {
//   bool? _online;

//   @override
//   void initState() {
//     super.initState();
//     _check();
//   }

//   Future<void> _check() async {
//     try {
//       final resp = await http
//           .get(Uri.parse('${SwasthyaApiService.baseUrl}/health'))
//           .timeout(const Duration(seconds: 5));
//       if (mounted) setState(() => _online = resp.statusCode == 200);
//     } catch (_) {
//       if (mounted) setState(() => _online = false);
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final color = _online == null
//         ? Colors.orange
//         : _online!
//             ? Colors.green
//             : Colors.red;
//     final msg = _online == null
//         ? 'Connecting to backend…'
//         : _online!
//             ? '✅ Backend online · ${SwasthyaApiService.baseUrl}'
//             : '❌ Backend offline · Update server IP in swasthya_api_service.dart';

//     return Container(
//       padding: const EdgeInsets.all(12),
//       decoration: BoxDecoration(
//         color: color.withOpacity(0.07),
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: color.withOpacity(0.3)),
//       ),
//       child: Row(
//         children: [
//           Icon(Icons.circle, color: color, size: 10),
//           const SizedBox(width: 8),
//           Expanded(
//             child: Text(msg,
//                 style: GoogleFonts.poppins(
//                     fontSize: 11, color: Colors.black87)),
//           ),
//           GestureDetector(
//             onTap: () {
//               setState(() => _online = null);
//               _check();
//             },
//             child: const Icon(Icons.refresh, size: 18, color: Colors.black54),
//           ),
//         ],
//       ),
//     );
//   }
// }
