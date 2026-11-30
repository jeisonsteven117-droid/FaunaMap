import 'package:flutter/material.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/features/feed/feed_screen.dart';
import 'package:faunamap/features/captura/captura_screen.dart';
import 'package:faunamap/features/validacion/validacion_screen.dart';
import 'package:faunamap/features/alertas/alertas_screen.dart';
import 'package:faunamap/features/mapa/mapa_screen.dart';
import 'package:faunamap/features/perfil/perfil_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FaunaApp());
}

class FaunaApp extends StatelessWidget {
  const FaunaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ciencia Ciudadana Fauna',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.accent,
          surface: AppColors.surface,
        ),
        scaffoldBackgroundColor: AppColors.background,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _indiceActual = 0;
  String _rolActual = 'ciudadano';

  void _alternarRol() {
    setState(() {
      _rolActual = _rolActual == 'ciudadano' ? 'experto' : 'ciudadano';
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pantallas = [
      FeedScreen(rolActual: _rolActual),
      MapaScreen(rolActual: _rolActual),
      CapturaScreen(
        onGuardado: () {
          setState(() => _indiceActual = 0);
        },
      ),
      _rolActual == 'experto'
          ? const ValidacionScreen()
          : const AlertasScreen(),
      PerfilScreen(rolActual: _rolActual),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'Registro de Fauna',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ActionChip(
              avatar: Icon(
                _rolActual == 'experto' ? Icons.verified_user : Icons.person,
                size: 16,
                color: AppColors.primary,
              ),
              label: Text(
                _rolActual == 'experto' ? 'Experto' : 'Ciudadano',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              backgroundColor: Colors.white,
              onPressed: _alternarRol,
            ),
          ),
        ],
      ),
      body: pantallas[_indiceActual],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indiceActual,
        onDestinationSelected: (index) {
          setState(() => _indiceActual = index);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Mapa',
          ),
          const NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Capturar',
          ),
          NavigationDestination(
            icon: Icon(
              _rolActual == 'experto'
                  ? Icons.fact_check_outlined
                  : Icons.warning_amber_outlined,
            ),
            selectedIcon: Icon(
              _rolActual == 'experto' ? Icons.fact_check : Icons.warning_amber,
            ),
            label: _rolActual == 'experto' ? 'Validar' : 'Alertas',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
