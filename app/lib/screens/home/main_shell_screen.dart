import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../database/database_helper.dart';
import '../../services/auth_service.dart';
import '../../services/sync_service.dart';
import '../bons/bons_list_screen.dart';
import '../bons/scan_ticket_screen.dart';
import '../profile/profile_screen.dart';
import '../stations/stations_list_screen.dart';
import '../vehicules/fleet_tabs_screen.dart';
import '../vehicules/vehicules_list_screen.dart';
import 'dashboard_screen.dart';

/// Coquille principale avec barre de navigation adaptée au rôle connecté.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;
  int _refreshSignal = 0;
  int _unsyncedCount = 0;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _refreshUnsyncedBadge();
  }

  Future<void> _refreshUnsyncedBadge() async {
    final count = await DatabaseHelper.instance.getUnsyncedCount();
    if (!mounted) return;
    setState(() => _unsyncedCount = count);
  }

  void _triggerDataRefresh() {
    setState(() => _refreshSignal++);
    _refreshUnsyncedBadge();
  }

  Future<void> _handleSync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final report = await SyncService.instance.synchronize();
    if (!mounted) return;
    setState(() => _syncing = false);
    _triggerDataRefresh();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(report.message),
        backgroundColor: report.success ? AppTheme.success : AppTheme.warning,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _openScanTicket() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ScanTicketScreen()),
    );
    if (created == true) {
      _triggerDataRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final isManagerOrAdmin = user?.isGestionnaireOuAdmin ?? false;
    final isAgent = user?.isAgentStation ?? false;

    final tabs = <_ShellTab>[
      _ShellTab(
        label: 'Accueil',
        title: 'Tableau de bord',
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
        showScanFab: true,
        builder: () => DashboardScreen(
          onSyncPressed: _handleSync,
          refreshSignal: _refreshSignal,
        ),
      ),
      _ShellTab(
        label: isManagerOrAdmin || isAgent ? 'Bons' : 'Mes bons',
        title: isManagerOrAdmin || isAgent
            ? 'Bons de carburant'
            : 'Mes bons de carburant',
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long,
        showScanFab: true,
        builder: () => BonsListScreen(
          refreshSignal: _refreshSignal,
          onDataChanged: _triggerDataRefresh,
        ),
      ),
      if (isManagerOrAdmin)
        _ShellTab(
          label: 'Flotte',
          title: 'Véhicules & Conducteurs',
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
          builder: () => FleetTabsScreen(
            refreshSignal: _refreshSignal,
            onDataChanged: _triggerDataRefresh,
          ),
        )
      else if (!isAgent)
        _ShellTab(
          label: 'Véhicules',
          title: 'Véhicules de la flotte',
          icon: Icons.directions_car_outlined,
          selectedIcon: Icons.directions_car,
          builder: () => VehiculesListScreen(
            refreshSignal: _refreshSignal,
            readOnly: true,
            onDataChanged: _triggerDataRefresh,
          ),
        ),
      if (isManagerOrAdmin || isAgent)
        _ShellTab(
          label: 'Stations',
          title: 'Stations-service',
          icon: Icons.local_gas_station_outlined,
          selectedIcon: Icons.local_gas_station,
          builder: () => StationsListScreen(
            refreshSignal: _refreshSignal,
            canManage: isManagerOrAdmin,
            onDataChanged: _triggerDataRefresh,
          ),
        ),
      _ShellTab(
        label: 'Profil',
        title: 'Mon profil & sync',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        builder: () => ProfileScreen(
          refreshSignal: _refreshSignal,
          onSyncCompleted: _triggerDataRefresh,
        ),
      ),
    ];

    final safeIndex = _selectedIndex >= tabs.length ? 0 : _selectedIndex;
    final currentTab = tabs[safeIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text(currentTab.title),
        actions: [
          IconButton(
            tooltip: 'Synchroniser avec l’API REST',
            onPressed: _syncing ? null : _handleSync,
            icon: _syncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Badge(
                    isLabelVisible: _unsyncedCount > 0,
                    label: Text('$_unsyncedCount'),
                    backgroundColor: AppTheme.secondary,
                    child: const Icon(Icons.sync),
                  ),
          ),
        ],
      ),
      body: currentTab.builder(),
      floatingActionButton: currentTab.showScanFab
          ? FloatingActionButton.extended(
              heroTag: 'scan_ticket_fab',
              onPressed: _openScanTicket,
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Scanner un ticket'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selectedIcon),
              label: t.label,
            ),
        ],
      ),
    );
  }
}

class _ShellTab {
  const _ShellTab({
    required this.label,
    required this.title,
    required this.icon,
    required this.selectedIcon,
    required this.builder,
    this.showScanFab = false,
  });

  final String label;
  final String title;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function() builder;
  final bool showScanFab;
}
