import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/kpi_card.dart';
import '../../components/status_badges.dart';
import '../../database/database_helper.dart';
import '../../models/vehicule_model.dart';
import 'vehicule_detail_screen.dart';
import 'vehicule_form_screen.dart';

/// Liste des véhicules avec recherche (plaque, modèle, conducteur), filtre état et accès aux détails.
class VehiculesListScreen extends StatefulWidget {
  const VehiculesListScreen({
    super.key,
    required this.refreshSignal,
    required this.readOnly,
    required this.onDataChanged,
  });

  final int refreshSignal;
  final bool readOnly;
  final VoidCallback onDataChanged;

  @override
  State<VehiculesListScreen> createState() => _VehiculesListScreenState();
}

class _VehiculesListScreenState extends State<VehiculesListScreen> {
  List<VehiculeModel> _vehicules = [];
  bool _loading = true;
  String _search = '';
  String _etatFilter = 'tous';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant VehiculesListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await DatabaseHelper.instance.getVehicules(query: _search);
    if (!mounted) return;
    setState(() {
      _vehicules = list;
      _loading = false;
    });
  }

  Future<void> _openForm([VehiculeModel? vehicule]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VehiculeFormScreen(vehicule: vehicule)),
    );
    if (saved == true) {
      await _load();
      widget.onDataChanged();
    }
  }

  Future<void> _openDetail(VehiculeModel vehicule) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VehiculeDetailScreen(
          vehiculeId: vehicule.id!,
          canEdit: !widget.readOnly,
          onDataChanged: widget.onDataChanged,
        ),
      ),
    );
    await _load();
  }

  IconData _iconForType(String type) => switch (type) {
        'camion' => Icons.local_shipping_outlined,
        'camionnette' => Icons.airport_shuttle_outlined,
        _ => Icons.directions_car_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final filtered = _etatFilter == 'tous'
        ? _vehicules
        : _vehicules.where((v) => v.etat == _etatFilter).toList();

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
                    hintText: 'Rechercher immatriculation, modèle, conducteur...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    _search = v;
                    _load();
                  },
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in const [
                        ('tous', 'Tous'),
                        ('actif', 'Actifs'),
                        ('maintenance', 'Maintenance'),
                        ('immobilise', 'Immobilisés'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(entry.$2),
                            selected: _etatFilter == entry.$1,
                            onSelected: (_) =>
                                setState(() => _etatFilter = entry.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.directions_car_outlined,
                        title: 'Aucun véhicule trouvé',
                        subtitle:
                            'Modifiez vos filtres ou ajoutez un nouveau véhicule.',
                        actionLabel:
                            widget.readOnly ? null : 'Ajouter un véhicule',
                        onAction: widget.readOnly ? null : () => _openForm(),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final v = filtered[index];
                            return Card(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _openDetail(v),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 24,
                                        backgroundColor: AppTheme.primary
                                            .withValues(alpha: 0.1),
                                        child: Icon(
                                          _iconForType(v.type),
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    v.immatriculation,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 15.5,
                                                    ),
                                                  ),
                                                ),
                                                VehiculeEtatBadge(etat: v.etat),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${v.marqueModele} • ${v.typeLabel} • ${v.carburant}',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: AppTheme.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${AppFormat.formatKm(v.kilometrage)}  •  Réservoir ${v.capaciteReservoir.toStringAsFixed(0)} L'
                                              '${v.conducteurNomComplet != null ? '\nConducteur : ${v.conducteurNomComplet}' : '\nNon affecté'}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: widget.readOnly
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add_vehicule_fab',
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Véhicule'),
            ),
    );
  }
}
