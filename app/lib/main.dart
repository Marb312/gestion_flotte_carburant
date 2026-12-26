import 'package:material_ui/material_ui.dart';

import 'components/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/main_shell_screen.dart';
import 'services/auth_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FleetFuelApp());
}

/// Application racine FleetFuel UIDT.
class FleetFuelApp extends StatelessWidget {
  const FleetFuelApp({super.key, this.skipSessionRestore = false});

  final bool skipSessionRestore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FleetFuel UIDT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildLightTheme(),
      home: skipSessionRestore ? const LoginScreen() : const _SplashGate(),
    );
  }
}

/// Vérifie la session persistée au démarrage avant d'afficher Login ou l'espace privé.
class _SplashGate extends StatefulWidget {
  const _SplashGate();

  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final user = await AuthService.instance.restoreSession();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            user != null ? const MainShellScreen() : const LoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppTheme.primary,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_gas_station_rounded,
              color: Colors.white,
              size: 64,
            ),
            SizedBox(height: 16),
            Text(
              'FleetFuel UIDT',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 20),
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}
