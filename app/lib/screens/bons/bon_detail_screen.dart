import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/status_badges.dart';
import '../../database/database_helper.dart';
import '../../models/bon_carburant_model.dart';
import '../../services/auth_service.dart';
import 'bon_form_screen.dart';

/// Écran de détail complet d'un bon de carburant : photo zoomable, validation/rejet, modification et suppression.
class BonDetailScreen extends StatefulWidget {
  const BonDetailScreen({
    super.key,
    required this.bonId,
    required this.onDataChanged,
  });

  final int bonId;
  final VoidCallback onDataChanged;

  @override
  State<BonDetailScreen> createState() => _BonDetailScreenState();
}

class _BonDetailScreenState extends State<BonDetailScreen> {
  BonCarburantModel? _bon;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final bon = await DatabaseHelper.instance.getBonById(widget.bonId);
    if (!mounted) return;
    setState(() {
      _bon = bon;
      _loading = false;
    });
  }

  Future<void> _validateBon() async {
    await DatabaseHelper.instance.updateBonStatut(widget.bonId, 'valide');
    widget.onDataChanged();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bon validé avec succès.'),
        backgroundColor: AppTheme.success,
      ),
    );
  }

  Future<void> _rejectBon() async {
    final controller = TextEditingController();
    final motif = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Rejeter ce bon'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Motif du rejet',
            hintText: 'Ex: montant incohérent, ticket illisible...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Rejeter'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (motif == null) return;

    await DatabaseHelper.instance.updateBonStatut(
      widget.bonId,
      'rejete',
      motifRejet: motif,
    );
    widget.onDataChanged();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bon rejeté.'),
        backgroundColor: AppTheme.danger,
      ),
    );
  }

  Future<void> _edit() async {
    if (_bon == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => BonFormScreen(existingBon: _bon)),
    );
    if (saved == true) {
      widget.onDataChanged();
      await _load();
    }
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Supprimer ce bon ?'),
        content: Text(
          'Voulez-vous supprimer définitivement ${_bon?.numeroBon} ?',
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
    await DatabaseHelper.instance.deleteBon(widget.bonId);
    widget.onDataChanged();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _openFullImage(String path) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            title: Text(_bon?.numeroBon ?? 'Photo du ticket'),
          ),
          body: Center(
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.file(File(path)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = _bon;
    final isManagerOrAdmin =
        AuthService.instance.currentUser?.isGestionnaireOuAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(b?.numeroBon ?? 'Détail du bon'),
        actions: [
          if (b != null) ...[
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
          : b == null
              ? const Center(child: Text('Bon introuvable.'))
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    // Montant & statuts
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                BonStatutBadge(statut: b.statut),
                                const SizedBox(width: 8),
                                SyncStatutBadge(statutSync: b.statutSync),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              AppFormat.formatFcfa(b.montant),
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                            ),
                            Text(
                              '${AppFormat.formatLitres(b.litres)} × ${b.prixUnitaire.round()} FCFA/L (${b.typeCarburant})',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (b.statut == 'rejete' &&
                                b.motifRejet.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.danger.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Motif du rejet : ${b.motifRejet}',
                                  style: const TextStyle(
                                    color: AppTheme.danger,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Informations détaillées
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Informations du ravitaillement',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _DetailRow('N° du bon', b.numeroBon),
                            _DetailRow(
                              'Date et heure',
                              AppFormat.formatDateHeure(b.dateHeure),
                            ),
                            _DetailRow('Station', b.stationNom ?? '—'),
                            _DetailRow(
                              'Véhicule',
                              '${b.vehiculeMarqueModele ?? ''} (${b.vehiculeImmatriculation ?? ''})',
                            ),
                            _DetailRow(
                              'Conducteur',
                              b.conducteurNomComplet ?? '—',
                            ),
                            _DetailRow(
                              'Kilométrage',
                              AppFormat.formatKm(b.kilometrage),
                            ),
                            _DetailRow('Carburant', b.typeCarburant),
                            _DetailRow('Litres', AppFormat.formatLitres(b.litres)),
                            _DetailRow(
                              'Prix unitaire',
                              '${b.prixUnitaire.round()} FCFA/L',
                            ),
                            _DetailRow(
                              'Montant total',
                              AppFormat.formatFcfa(b.montant),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Photo du ticket
                    if (b.cheminImage.isNotEmpty &&
                        File(b.cheminImage).existsSync()) ...[
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Padding(
                              padding: EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Icon(Icons.photo_outlined,
                                      color: AppTheme.primary),
                                  SizedBox(width: 8),
                                  Text(
                                    'Photo du ticket (toucher pour zoomer)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => _openFullImage(b.cheminImage),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxHeight: 280),
                                child: Image.file(
                                  File(b.cheminImage),
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Actions gestionnaire / admin
                    if (isManagerOrAdmin) ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed:
                                  b.statut == 'rejete' ? null : _rejectBon,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.danger,
                                side: const BorderSide(color: AppTheme.danger),
                              ),
                              icon: const Icon(Icons.close),
                              label: const Text('Rejeter'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed:
                                  b.statut == 'valide' ? null : _validateBon,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.success,
                              ),
                              icon: const Icon(Icons.check),
                              label: const Text('Valider'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
