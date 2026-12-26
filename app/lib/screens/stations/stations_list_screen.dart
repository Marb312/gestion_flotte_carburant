import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/kpi_card.dart';
import '../../database/database_helper.dart';
import '../../models/station_model.dart';
import 'station_form_screen.dart';

/// Liste des stations-service avec recherche, filtre actives/toutes et gestion CRUD (gestionnaire/admin).
class StationsListScreen extends StatefulWidget {
  const StationsListScreen({
    super.key,
    required this.refreshSignal,
    required this.canManage,
    required this.onDataChanged,
  });

  final int refreshSignal;
  final bool canManage;
  final VoidCallback onDataChanged;

  @override
  State<StationsListScreen> createState() => _StationsListScreenState();
}

class _StationsListScreenState extends State<StationsListScreen> {
  List<StationModel> _stations = [];
  bool _loading = true;
  bool _showInactive = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant StationsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await DatabaseHelper.instance
        .getStations(includeInactive: _showInactive);
    if (!mounted) return;
    setState(() {
      _stations = list;
      _loading = false;
    });
  }

  Future<void> _toggleActive(StationModel station) async {
    await DatabaseHelper.instance.updateStation(
      station.copyWith(actif: !station.actif),
    );
    await _load();
    widget.onDataChanged();
  }

  Future<void> _openForm([StationModel? station]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => StationFormScreen(station: station)),
    );
    if (saved == true) {
      await _load();
      widget.onDataChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _stations
        : _stations
            .where(
              (s) =>
                  s.nom.toLowerCase().contains(q) ||
                  s.ville.toLowerCase().contains(q) ||
                  s.adresse.toLowerCase().contains(q),
            )
            .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Rechercher une station ou une ville...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilterChip(
                      label: const Text('Inclure désactivées'),
                      selected: _showInactive,
                      onSelected: (v) {
                        setState(() => _showInactive = v);
                        _load();
                      },
                    ),
                    const Spacer(),
                    Text(
                      '${filtered.length} station(s)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.local_gas_station_outlined,
                        title: 'Aucune station trouvée',
                        subtitle: 'Ajustez votre recherche ou ajoutez une station.',
                        actionLabel:
                            widget.canManage ? 'Ajouter une station' : null,
                        onAction: widget.canManage ? () => _openForm() : null,
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final s = filtered[index];
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor: (s.actif
                                          ? AppTheme.primary
                                          : Colors.grey)
                                      .withValues(alpha: 0.14),
                                  child: Icon(
                                    Icons.local_gas_station,
                                    color: s.actif
                                        ? AppTheme.primary
                                        : Colors.grey,
                                  ),
                                ),
                                title: Text(
                                  s.nom,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    decoration: s.actif
                                        ? null
                                        : TextDecoration.lineThrough,
                                    color: s.actif
                                        ? AppTheme.textPrimary
                                        : AppTheme.textSecondary,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 2),
                                    Text('${s.adresse} • ${s.ville}'),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Carburants : ${s.carburants}'
                                      '${s.contact.isNotEmpty ? '  •  Tél : ${s.contact}' : ''}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: widget.canManage
                                    ? PopupMenuButton<String>(
                                        onSelected: (value) {
                                          if (value == 'edit') {
                                            _openForm(s);
                                          } else if (value == 'toggle') {
                                            _toggleActive(s);
                                          }
                                        },
                                        itemBuilder: (_) => [
                                          const PopupMenuItem(
                                            value: 'edit',
                                            child: Text('Modifier'),
                                          ),
                                          PopupMenuItem(
                                            value: 'toggle',
                                            child: Text(
                                              s.actif
                                                  ? 'Désactiver'
                                                  : 'Réactiver',
                                            ),
                                          ),
                                        ],
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: widget.canManage
          ? FloatingActionButton.extended(
              heroTag: 'add_station_fab',
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Station'),
            )
          : null,
    );
  }
}
