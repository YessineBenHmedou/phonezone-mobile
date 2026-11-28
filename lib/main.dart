import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/api_service.dart';
import 'screens/pairing_screen.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final apiService = ApiService();
  await apiService.init();

  runApp(const PhoneZoneCompanionApp());
}

class PhoneZoneCompanionApp extends StatelessWidget {
  const PhoneZoneCompanionApp({super.key});

  @override
  Widget build(BuildContext context) {
    final apiService = ApiService();

    final Widget start;
    if (!apiService.isConnected) {
      start = const PairingScreen();
    } else if (!apiService.isLoggedIn) {
      start = const LoginScreen();
    } else {
      start = const HomeScreen();
    }

    return MaterialApp(
      title: 'PhoneZone Compagnon',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFF4F46E5),
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF4F46E5),
          secondary: Color(0xFF10B981),
          surface: Color(0xFF1E293B),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E293B),
          elevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        useMaterial3: true,
      ),
      home: start,
    );
  }
}
