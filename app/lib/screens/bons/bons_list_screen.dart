import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/kpi_card.dart';
import '../../components/status_badges.dart';
import '../../database/database_helper.dart';
import '../../models/bon_carburant_model.dart';
import '../../models/conducteur_model.dart';
import '../../models/station_model.dart';
import '../../models/vehicule_model.dart';
import '../../services/auth_service.dart';
import 'bon_detail_screen.dart';

/// Liste des bons de carburant avec recherche et filtres (date, véhicule, conducteur, station, statut).
class BonsListScreen extends StatefulWidget {
  const BonsListScreen({
    super.key,
    required this.refreshSignal,
    required this.onDataChanged,
  });

  final int refreshSignal;
  final VoidCallback onDataChanged;

  @override
  State<BonsListScreen> createState() => _BonsListScreenState();
}

class _BonsListScreenState extends State<BonsListScreen> {
  List<BonCarburantModel> _bons = [];
  List<VehiculeModel> _vehicules = [];
  List<StationModel> _stations = [];
  List<ConducteurModel> _conducteurs = [];

  bool _loading = true;
  bool _showFilters = false;

  String _search = '';
  String? _statutFilter;
  int? _vehiculeFilter;
  int? _stationFilter;
  int? _conducteurFilter;
  DateTime? _dateDebut;
  DateTime? _dateFin;

  @override
  void initState() {
    super.initState();
    _loadRefsAndBons();
  }

  @override
  void didUpdateWidget(covariant BonsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadRefsAndBons();
    }
  }

  Future<void> _loadRefsAndBons() async {
    final db = DatabaseHelper.instance;
    final vehicules = await db.getVehicules();
    final stations = await db.getStations();
    final conducteurs = await db.getConducteurs();
    if (!mounted) return;
    _vehicules = vehicules;
    _stations = stations;
    _conducteurs = conducteurs;
    await _loadBons();
  }

  Future<void> _loadBons() async {
    setState(() => _loading = true);
    final user = AuthService.instance.currentUser;
    final enforcedConducteur =
        (user != null && user.isConducteur) ? user.conducteurId : _conducteurFilter;

    final list = await DatabaseHelper.instance.getBons(
      query: _search,
      statut: _statutFilter,
      vehiculeId: _vehiculeFilter,
      stationId: _stationFilter,
      conducteurId: enforcedConducteur,
      dateDebut: _dateDebut?.toIso8601String().substring(0, 10),
      dateFin: _dateFin?.toIso8601String().substring(0, 10),
    );
    if (!mounted) return;
    setState(() {
      _bons = list;
      _loading = false;
    });
  }

  void _resetFilters() {
    setState(() {
      _statutFilter = null;
      _vehiculeFilter = null;
      _stationFilter = null;
      _conducteurFilter = null;
      _dateDebut = null;
      _dateFin = null;
    });
    _loadBons();
  }

  int get _activeFilterCount {
    int n = 0;
    if (_statutFilter != null) n++;
    if (_vehiculeFilter != null) n++;
    if (_stationFilter != null) n++;
    if (_conducteurFilter != null) n++;
    if (_dateDebut != null) n++;
    if (_dateFin != null) n++;
    return n;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = (isStart ? _dateDebut : _dateFin) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _dateDebut = picked;
      } else {
        _dateFin = picked;
      }
    });
    _loadBons();
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final isConducteur = user?.isConducteur ?? false;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Rechercher N° bon, plaque, station...',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (v) {
                        _search = v;
                        _loadBons();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Badge(
                    isLabelVisible: _activeFilterCount > 0,
                    label: Text('$_activeFilterCount'),
                    child: IconButton.filledTonal(
                      tooltip: 'Filtres avancés',
                      onPressed: () =>
                          setState(() => _showFilters = !_showFilters),
                      icon: Icon(
                        _showFilters ? Icons.filter_list_off : Icons.filter_list,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const [
                      (null, 'Tous'),
                      ('en_attente', 'En attente'),
                      ('valide', 'Validés'),
                      ('rejete', 'Rejetés'),
                      ('cree', 'Créés'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(entry.$2),
                          selected: _statutFilter == entry.$1,
                          onSelected: (_) {
                            setState(() => _statutFilter = entry.$1);
                            _loadBons();
                          },
                        ),
                      ),
                  ],
                ),
              ),
              if (_showFilters) ...[
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        DropdownButtonFormField<int?>(
                          initialValue: _vehiculeFilter,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Véhicule',
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Tous les véhicules'),
                            ),
                            ..._vehicules.map(
                              (v) => DropdownMenuItem<int?>(
                                value: v.id,
                                child: Text(
                                  '${v.immatriculation} • ${v.marqueModele}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() => _vehiculeFilter = v);
                            _loadBons();
                          },
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int?>(
                          initialValue: _stationFilter,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Station',
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Toutes les stations'),
                            ),
                            ..._stations.map(
                              (s) => DropdownMenuItem<int?>(
                                value: s.id,
                                child: Text(
                                  s.nom,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() => _stationFilter = v);
                            _loadBons();
                          },
                        ),
                        if (!isConducteur) ...[
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int?>(
                            initialValue: _conducteurFilter,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Conducteur',
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text('Tous les conducteurs'),
                              ),
                              ..._conducteurs.map(
                                (c) => DropdownMenuItem<int?>(
                                  value: c.id,
                                  child: Text(c.nomComplet),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() => _conducteurFilter = v);
                              _loadBons();
                            },
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDate(isStart: true),
                                icon: const Icon(Icons.date_range, size: 16),
                                label: Text(
                                  _dateDebut == null
                                      ? 'Date début'
                                      : AppFormat.formatDate(
                                          _dateDebut!.toIso8601String(),
                                        ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDate(isStart: false),
                                icon: const Icon(Icons.date_range, size: 16),
                                label: Text(
                                  _dateFin == null
                                      ? 'Date fin'
                                      : AppFormat.formatDate(
                                          _dateFin!.toIso8601String(),
                                        ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_activeFilterCount > 0)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _resetFilters,
                              child: const Text('Réinitialiser les filtres'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _bons.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.receipt_long_outlined,
                      title: 'Aucun bon trouvé',
                      subtitle:
                          'Utilisez le bouton « Scanner un ticket » ou ajustez vos filtres.',
                    )
                  : RefreshIndicator(
                      onRefresh: _loadBons,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
                        itemCount: _bons.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final b = _bons[index];
                          return Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => BonDetailScreen(
                                      bonId: b.id!,
                                      onDataChanged: widget.onDataChanged,
                                    ),
                                  ),
                                );
                                await _loadBons();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            b.numeroBon,
                                            style: const TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.primary,
                                            ),
                                          ),
                                        ),
                                        BonStatutBadge(statut: b.statut),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${b.vehiculeImmatriculation ?? ''} • ${b.stationNom ?? ''}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${b.conducteurNomComplet ?? ''} • ${AppFormat.formatDateHeure(b.dateHeure)}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Text(
                                          '${AppFormat.formatLitres(b.litres)} (${b.typeCarburant})',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          AppFormat.formatFcfa(b.montant),
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        SyncStatutBadge(
                                          statutSync: b.statutSync,
                                        ),
                                        if (b.cheminImage.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          const Icon(
                                            Icons.attach_file,
                                            size: 14,
                                            color: AppTheme.textSecondary,
                                          ),
                                          const Text(
                                            'Photo',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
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
    );
  }
}
