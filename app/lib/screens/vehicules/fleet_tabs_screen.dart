import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../conducteurs/conducteurs_list_screen.dart';
import 'vehicules_list_screen.dart';

/// Vue regroupant la gestion des véhicules et des conducteurs dans 2 onglets.
class FleetTabsScreen extends StatelessWidget {
  const FleetTabsScreen({
    super.key,
    required this.refreshSignal,
    required this.onDataChanged,
  });

  final int refreshSignal;
  final VoidCallback onDataChanged;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: AppTheme.primary,
              unselectedLabelColor: AppTheme.textSecondary,
              indicatorColor: AppTheme.secondary,
              tabs: [
                Tab(
                  icon: Icon(Icons.directions_car_outlined),
                  text: 'Véhicules',
                ),
                Tab(
                  icon: Icon(Icons.people_outline),
                  text: 'Conducteurs',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                VehiculesListScreen(
                  refreshSignal: refreshSignal,
                  readOnly: false,
                  onDataChanged: onDataChanged,
                ),
                ConducteursListScreen(
                  refreshSignal: refreshSignal,
                  onDataChanged: onDataChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
