import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/status_badges.dart';
import '../../database/database_helper.dart';
import '../../models/affectation_model.dart';
import '../../models/bon_carburant_model.dart';
import '../../models/vehicule_model.dart';
import '../bons/bon_detail_screen.dart';
import 'vehicule_form_screen.dart';

/// Page détaillée d'un véhicule : fiche technique, historique des affectations et historique des pleins.
class VehiculeDetailScreen extends StatefulWidget {
  const VehiculeDetailScreen({
    super.key,
    required this.vehiculeId,
    required this.canEdit,
    required this.onDataChanged,
  });

  final int vehiculeId;
  final bool canEdit;
  final VoidCallback onDataChanged;

  @override
  State<VehiculeDetailScreen> createState() => _VehiculeDetailScreenState();
}

class _VehiculeDetailScreenState extends State<VehiculeDetailScreen> {
  VehiculeModel? _vehicule;
  List<AffectationModel> _affectations = [];
  List<BonCarburantModel> _bons = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final v = await DatabaseHelper.instance.getVehiculeById(widget.vehiculeId);
    final affs = await DatabaseHelper.instance
        .getAffectationsForVehicule(widget.vehiculeId);
    final bons =
        await DatabaseHelper.instance.getBons(vehiculeId: widget.vehiculeId);
    if (!mounted) return;
    setState(() {
      _vehicule = v;
      _affectations = affs;
      _bons = bons;
      _loading = false;
    });
  }

  Future<void> _edit() async {
    if (_vehicule == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VehiculeFormScreen(vehicule: _vehicule),
      ),
    );
    if (saved == true) {
      await _load();
      widget.onDataChanged();
    }
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Supprimer ce véhicule ?'),
        content: Text(
          'Voulez-vous vraiment supprimer ${_vehicule?.immatriculation} ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await DatabaseHelper.instance.deleteVehicule(widget.vehiculeId);
      widget.onDataChanged();
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppTheme.danger,
        ),
      );
    }
  }

  double? _computeAvgConsumption() {
    final valid = _bons.where((b) => b.statut != 'rejete').toList()
      ..sort((a, b) => a.kilometrage.compareTo(b.kilometrage));
    if (valid.length < 2) return null;
    final dist = valid.last.kilometrage - valid.first.kilometrage;
    if (dist <= 0) return null;
    final litres = valid.skip(1).fold<double>(0, (s, b) => s + b.litres);
    return (litres / dist) * 100;
  }

  @override
  Widget build(BuildContext context) {
    final v = _vehicule;
    return Scaffold(
      appBar: AppBar(
        title: Text(v?.immatriculation ?? 'Détail véhicule'),
        actions: [
          if (widget.canEdit && v != null) ...[
            IconButton(
              tooltip: 'Modifier',
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : v == null
              ? const Center(child: Text('Véhicule introuvable.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      // Fiche technique
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      v.marqueModele,
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  VehiculeEtatBadge(etat: v.etat),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _InfoRow('Immatriculation', v.immatriculation),
                              _InfoRow('Type', v.typeLabel),
                              _InfoRow('Carburant', v.carburant),
                              _InfoRow(
                                'Capacité réservoir',
                                '${v.capaciteReservoir.toStringAsFixed(0)} L',
                              ),
                              _InfoRow(
                                'Kilométrage actuel',
                                AppFormat.formatKm(v.kilometrage),
                              ),
                              _InfoRow(
                                'Conducteur actuel',
                                v.conducteurNomComplet ?? 'Non affecté',
                              ),
                              if (_computeAvgConsumption() != null)
                                _InfoRow(
                                  'Conso. moyenne',
                                  '${_computeAvgConsumption()!.toStringAsFixed(1)} L/100 km',
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Historique des affectations
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.history, color: AppTheme.primary),
                                  SizedBox(width: 8),
                                  Text(
                                    'Historique des affectations',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_affectations.isEmpty)
                                const Text(
                                  'Aucune affectation enregistrée.',
                                  style:
                                      TextStyle(color: AppTheme.textSecondary),
                                )
                              else
                                ..._affectations.map(
                                  (a) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      a.estActive
                                          ? Icons.person
                                          : Icons.person_outline,
                                      color: a.estActive
                                          ? AppTheme.success
                                          : AppTheme.textSecondary,
                                    ),
                                    title: Text(
                                      a.conducteurNomComplet ?? 'Conducteur',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'Du ${AppFormat.formatDate(a.dateDebut)}'
                                      '${a.estActive ? ' (en cours)' : ' au ${AppFormat.formatDate(a.dateFin!)}'}'
                                      '${a.notes.isNotEmpty ? '\n${a.notes}' : ''}',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Historique des pleins
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.local_gas_station_outlined,
                                    color: AppTheme.secondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Historique des pleins (${_bons.length})',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_bons.isEmpty)
                                const Text(
                                  'Aucun plein enregistré pour ce véhicule.',
                                  style:
                                      TextStyle(color: AppTheme.textSecondary),
                                )
                              else
                                ..._bons.map(
                                  (b) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      '${b.numeroBon} • ${AppFormat.formatFcfa(b.montant)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${AppFormat.formatDateHeure(b.dateHeure)} • ${b.stationNom ?? ''}\n'
                                      '${AppFormat.formatLitres(b.litres)} • ${AppFormat.formatKm(b.kilometrage)}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    trailing: BonStatutBadge(statut: b.statut),
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => BonDetailScreen(
                                            bonId: b.id!,
                                            onDataChanged: widget.onDataChanged,
                                          ),
                                        ),
                                      );
                                      await _load();
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
