// // lib/src/views/license/license_gate.dart
// //
// // Put this where AppShell currently sits as `home:` in your GetMaterialApp.
// // It owns the license check and swaps between the four possible screens:
// //
// //   loading                              → spinner
// //   clockTampered                        → ClockErrorScreen (blocking)
// //   needsSetup / waitingForRegistration  → ActivationScreen
// //   expired                              → KeyScreen
// //   active                               → AppShell (your actual app)

// import 'package:flutter/material.dart';
// import 'package:posora/src/theme/ai_app_theme.dart';
// import 'package:posora/src/views/home/app_shall.dart';

// import 'activation_screen.dart';
// import 'clock_error_screen.dart';
// import 'key_screen.dart';
// import 'license_models.dart';
// import 'license_service.dart';

// class LicenseGate extends StatefulWidget {
//   const LicenseGate({super.key});

//   @override
//   State<LicenseGate> createState() => _LicenseGateState();
// }

// class _LicenseGateState extends State<LicenseGate> {
//   LicenseState? _state;

//   @override
//   void initState() {
//     super.initState();
//     _load();
//   }

//   Future<void> _load() async {
//     final s = await LicenseService.instance.load();
//     if (mounted) setState(() => _state = s);
//   }

//   @override
//   Widget build(BuildContext context) {
//     final s = _state;

//     if (s == null) {
//       return Scaffold(
//         backgroundColor: C.bg,
//         body: Center(
//           child: CircularProgressIndicator(color: AppColors.primary),
//         ),
//       );
//     }

//     switch (s.stage) {
//       case LicenseStage.clockTampered:
//         return ClockErrorScreen(onResolved: _load);

//       case LicenseStage.needsSetup:
//       case LicenseStage.waitingForRegistration:
//         return ActivationScreen(onActivated: _load);

//       case LicenseStage.expired:
//         return KeyScreen(onActivated: _load);

//       case LicenseStage.active:
//         return const AppShell();

//       case LicenseStage.loading:
//         return Scaffold(
//           backgroundColor: C.bg,
//           body: Center(
//             child: CircularProgressIndicator(color: AppColors.primary),
//           ),
//         );
//     }
//   }
// }
