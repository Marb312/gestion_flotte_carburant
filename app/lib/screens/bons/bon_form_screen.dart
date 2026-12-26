import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/kpi_card.dart';
import '../../database/database_helper.dart';
import '../../models/bon_carburant_model.dart';
import '../../models/conducteur_model.dart';
import '../../models/station_model.dart';
import '../../models/vehicule_model.dart';
import '../../services/auth_service.dart';
import '../../services/ocr_service.dart';
import '../../services/sync_service.dart';
import '../../services/validation_service.dart';

/// Formulaire de vérification/création/modification d'un bon de carburant avec contrôles métier et anti-doublon.
class BonFormScreen extends StatefulWidget {
  const BonFormScreen({
    super.key,
    this.existingBon,
    this.ocrData,
    this.imagePath,
  });

  final BonCarburantModel? existingBon;
  final TicketOcrData? ocrData;
  final String? imagePath;

  @override
  State<BonFormScreen> createState() => _BonFormScreenState();
}

class _BonFormScreenState extends State<BonFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _numeroController = TextEditingController();
  final _kmController = TextEditingController();
  final _litresController = TextEditingController();
  final _prixUnitaireController = TextEditingController();
  final _montantController = TextEditingController();

  DateTime _selectedDateTime = DateTime.now();
  String _typeCarburant = 'Gasoil';
  String _statut = 'en_attente';
  int? _stationId;
  int? _vehiculeId;
  int? _conducteurId;
  String _imagePath = '';

  List<StationModel> _stations = [];
  List<VehiculeModel> _vehicules = [];
  List<ConducteurModel> _conducteurs = [];

  bool _loadingRefs = true;
  bool _saving = false;
  String? _errorMessage;
  bool _forceIgnoreMileage = false;

  bool get _isEdit => widget.existingBon != null;

  @override
  void initState() {
    super.initState();
    _loadReferenceData();
  }

  @override
  void dispose() {
    _numeroController.dispose();
    _kmController.dispose();
    _litresController.dispose();
    _prixUnitaireController.dispose();
    _montantController.dispose();
    super.dispose();
  }

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[àâä]'), 'a')
      .replaceAll(RegExp(r'[îï]'), 'i')
      .replaceAll(RegExp(r'[ôö]'), 'o')
      .replaceAll(RegExp(r'[ùûü]'), 'u')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<void> _loadReferenceData() async {
    final db = DatabaseHelper.instance;
    final stations = await db.getStations(includeInactive: _isEdit);
    final vehicules = await db.getVehicules();
    final conducteurs = await db.getConducteurs();

    if (!mounted) return;
    _stations = stations;
    _vehicules = vehicules;
    _conducteurs = conducteurs;

    final existing = widget.existingBon;
    final ocr = widget.ocrData;

    if (existing != null) {
      _numeroController.text = existing.numeroBon;
      _selectedDateTime =
          DateTime.tryParse(existing.dateHeure) ?? DateTime.now();
      _stationId = existing.stationId;
      _vehiculeId = existing.vehiculeId;
      _conducteurId = existing.conducteurId;
      _typeCarburant = existing.typeCarburant;
      _kmController.text = existing.kilometrage.toString();
      _litresController.text = existing.litres.toStringAsFixed(2);
      _prixUnitaireController.text = existing.prixUnitaire.round().toString();
      _montantController.text = existing.montant.round().toString();
      _statut = existing.statut;
      _imagePath = existing.cheminImage;
    } else {
      _imagePath = widget.imagePath ?? '';
      final currentUser = AuthService.instance.currentUser;
      if (currentUser != null &&
          currentUser.isConducteur &&
          currentUser.conducteurId != null &&
          _conducteurs.any((c) => c.id == currentUser.conducteurId)) {
        _conducteurId = currentUser.conducteurId;
      }

      if (ocr != null) {
        if (ocr.numeroBon != null) _numeroController.text = ocr.numeroBon!;
        if (ocr.dateHeureIso != null) {
          _selectedDateTime =
              DateTime.tryParse(ocr.dateHeureIso!) ?? DateTime.now();
        }
        if (ocr.kilometrage != null) {
          _kmController.text = ocr.kilometrage.toString();
        }
        if (ocr.litres != null) {
          _litresController.text = ocr.litres!.toStringAsFixed(2);
        }
        if (ocr.prixUnitaire != null) {
          _prixUnitaireController.text = ocr.prixUnitaire!.round().toString();
        }
        if (ocr.montant != null) {
          _montantController.text = ocr.montant!.round().toString();
        }
        if (ocr.typeCarburant != null) {
          _typeCarburant = ocr.typeCarburant!;
        }

        // Correspondance station
        if (ocr.station != null) {
          final target = _norm(ocr.station!);
          for (final s in _stations) {
            if (_norm(s.nom).contains(target) ||
                target.contains(_norm(s.nom)) ||
                target.contains(_norm(s.ville))) {
              _stationId = s.id;
              break;
            }
          }
        }

        // Correspondance véhicule (plaque en priorité, puis marque/modèle)
        if (ocr.immatriculation != null) {
          final plate = ocr.immatriculation!.toUpperCase();
          for (final v in _vehicules) {
            if (v.immatriculation.toUpperCase() == plate) {
              _vehiculeId = v.id;
              break;
            }
          }
        }
        if (_vehiculeId == null && ocr.vehiculeLabel != null) {
          final target = _norm(ocr.vehiculeLabel!);
          for (final v in _vehicules) {
            if (_norm(v.marqueModele).contains(target) ||
                target.contains(_norm(v.marqueModele))) {
              _vehiculeId = v.id;
              break;
            }
          }
        }

        // Correspondance conducteur
        if (ocr.conducteurNom != null) {
          final target = _norm(ocr.conducteurNom!);
          for (final c in _conducteurs) {
            final full1 = _norm('${c.prenom} ${c.nom}');
            final full2 = _norm('${c.nom} ${c.prenom}');
            if (target.contains(_norm(c.nom)) &&
                (target.contains(_norm(c.prenom)) ||
                    full1 == target ||
                    full2 == target)) {
              _conducteurId = c.id;
              break;
            }
          }
        }
      }

      _stationId ??= _stations.isNotEmpty ? _stations.first.id : null;
      _vehiculeId ??= _vehicules.isNotEmpty ? _vehicules.first.id : null;
      _conducteurId ??= _conducteurs.isNotEmpty ? _conducteurs.first.id : null;
    }

    setState(() => _loadingRefs = false);
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (!mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _selectedDateTime.hour,
        time?.minute ?? _selectedDateTime.minute,
      );
    });
  }

  void _recalculateMontant() {
    final l = double.tryParse(_litresController.text.replaceAll(',', '.'));
    final pu =
        double.tryParse(_prixUnitaireController.text.replaceAll(',', '.'));
    if (l != null && pu != null && l > 0 && pu > 0) {
      setState(() {
        _montantController.text = (l * pu).round().toString();
      });
    }
  }

  String _toIso(DateTime dt) {
    final yyyy = dt.year.toString().padLeft(4, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$yyyy-$mm-${dd}T$hh:$min:00';
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;
    if (_stationId == null || _vehiculeId == null || _conducteurId == null) {
      setState(() {
        _errorMessage =
            'Veuillez sélectionner une station, un véhicule et un conducteur.';
      });
      return;
    }

    final vehicule = _vehicules.firstWhere((v) => v.id == _vehiculeId);
    final litres = double.parse(
      _litresController.text.trim().replaceAll(' ', '').replaceAll(',', '.'),
    );
    final prixUnitaire = double.parse(
      _prixUnitaireController.text
          .trim()
          .replaceAll(' ', '')
          .replaceAll(',', '.'),
    );
    final montant = double.parse(
      _montantController.text.trim().replaceAll(' ', '').replaceAll(',', '.'),
    );
    final kilometrage = int.parse(
      _kmController.text.trim().replaceAll(' ', ''),
    );

    final validation = ValidationService.validateBon(
      numeroBon: _numeroController.text,
      litres: litres,
      prixUnitaire: prixUnitaire,
      montant: montant,
      kilometrage: kilometrage,
      capaciteReservoir: vehicule.capaciteReservoir,
      kilometragePrecedent: vehicule.kilometrage,
      ignoreMileageCheck: _isEdit || _forceIgnoreMileage,
    );

    if (!validation.isValid) {
      setState(() => _errorMessage = validation.errors.join('\n• '));
      return;
    }

    setState(() => _saving = true);
    try {
      final user = AuthService.instance.currentUser;
      final safeStatut = (user?.isGestionnaireOuAdmin ?? false)
          ? _statut
          : (_isEdit ? widget.existingBon!.statut : 'en_attente');

      final model = BonCarburantModel(
        id: widget.existingBon?.id,
        numeroBon: _numeroController.text.trim().toUpperCase(),
        dateHeure: _toIso(_selectedDateTime),
        vehiculeId: _vehiculeId!,
        conducteurId: _conducteurId!,
        stationId: _stationId!,
        typeCarburant: _typeCarburant,
        litres: litres,
        prixUnitaire: prixUnitaire,
        montant: montant,
        kilometrage: kilometrage,
        statut: safeStatut,
        motifRejet: widget.existingBon?.motifRejet ?? '',
        cheminImage: _imagePath,
        statutSync: 'local',
      );

      if (_isEdit) {
        await DatabaseHelper.instance.updateBon(model);
      } else {
        await DatabaseHelper.instance.insertBon(model);
      }

      // Tentative de synchronisation silencieuse non-bloquante
      SyncService.instance.synchronize().ignore();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? 'Bon ${model.numeroBon} mis à jour dans SQLite.'
                : 'Bon ${model.numeroBon} enregistré localement (SQLite).',
          ),
          backgroundColor: AppTheme.success,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isManagerOrAdmin =
        AuthService.instance.currentUser?.isGestionnaireOuAdmin ?? false;
    final selectedVehicule =
        _vehicules.where((v) => v.id == _vehiculeId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Modifier le bon' : 'Vérifier & enregistrer'),
      ),
      body: _loadingRefs
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_imagePath.isNotEmpty &&
                        File(_imagePath).existsSync()) ...[
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: SizedBox(
                          height: 150,
                          child: Image.file(
                            File(_imagePath),
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_errorMessage != null) ...[
                      ErrorBanner(message: '• $_errorMessage'),
                      const SizedBox(height: 12),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _numeroController,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'N° du bon (unique) *',
                                hintText: 'BC-2026-0142',
                                prefixIcon: Icon(Icons.confirmation_number_outlined),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Le numéro du bon est obligatoire.'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: _pickDateTime,
                              borderRadius: BorderRadius.circular(12),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Date et heure *',
                                  prefixIcon: Icon(Icons.calendar_today_outlined),
                                ),
                                child: Text(
                                  AppFormat.formatDateHeure(
                                    _toIso(_selectedDateTime),
                                  ),
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              initialValue:
                                  _stations.any((s) => s.id == _stationId)
                                      ? _stationId
                                      : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Station-service *',
                                prefixIcon: Icon(Icons.local_gas_station_outlined),
                              ),
                              items: _stations
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s.id,
                                      child: Text(
                                        s.nom,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(() => _stationId = v),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              initialValue:
                                  _vehicules.any((v) => v.id == _vehiculeId)
                                      ? _vehiculeId
                                      : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Véhicule et plaque *',
                                prefixIcon: Icon(Icons.directions_car_outlined),
                              ),
                              items: _vehicules
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v.id,
                                      child: Text(
                                        '${v.immatriculation} • ${v.marqueModele}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(() => _vehiculeId = v),
                            ),
                            if (selectedVehicule != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6, left: 4),
                                child: Text(
                                  'Réservoir max : ${selectedVehicule.capaciteReservoir.toStringAsFixed(0)} L  •  Dernier km : ${AppFormat.formatKm(selectedVehicule.kilometrage)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              initialValue:
                                  _conducteurs.any((c) => c.id == _conducteurId)
                                      ? _conducteurId
                                      : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Conducteur *',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              items: _conducteurs
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c.id,
                                      child: Text(c.nomComplet),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _conducteurId = v),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _typeCarburant,
                              decoration: const InputDecoration(
                                labelText: 'Type de carburant *',
                                prefixIcon: Icon(Icons.water_drop_outlined),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Gasoil',
                                  child: Text('Gasoil'),
                                ),
                                DropdownMenuItem(
                                  value: 'Super sans plomb',
                                  child: Text('Super sans plomb'),
                                ),
                                DropdownMenuItem(
                                  value: 'Autre',
                                  child: Text('Autre'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _typeCarburant = v);
                                }
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _kmController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Kilométrage (km) *',
                                prefixIcon: Icon(Icons.speed_outlined),
                              ),
                              validator: (v) {
                                final i = int.tryParse(
                                  (v ?? '').replaceAll(' ', ''),
                                );
                                if (i == null || i < 0) return 'Valeur invalide';
                                return null;
                              },
                            ),
                            if (!_isEdit)
                              CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: _forceIgnoreMileage,
                                onChanged: (v) => setState(
                                  () => _forceIgnoreMileage = v ?? false,
                                ),
                                title: const Text(
                                  'Saisie rétroactive (ignorer le contrôle km > précédent)',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _litresController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Litres *',
                                      hintText: '85.00',
                                    ),
                                    validator: (v) {
                                      final d = double.tryParse(
                                        (v ?? '')
                                            .replaceAll(' ', '')
                                            .replaceAll(',', '.'),
                                      );
                                      if (d == null || d <= 0) return 'Invalide';
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextFormField(
                                    controller: _prixUnitaireController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Prix/L (FCFA) *',
                                      hintText: '755',
                                    ),
                                    validator: (v) {
                                      final d = double.tryParse(
                                        (v ?? '')
                                            .replaceAll(' ', '')
                                            .replaceAll(',', '.'),
                                      );
                                      if (d == null || d <= 0) return 'Invalide';
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _montantController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Montant total (FCFA) *',
                                      prefixIcon: Icon(Icons.payments_outlined),
                                    ),
                                    validator: (v) {
                                      final d = double.tryParse(
                                        (v ?? '')
                                            .replaceAll(' ', '')
                                            .replaceAll(',', '.'),
                                      );
                                      if (d == null || d <= 0) return 'Invalide';
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: IconButton.filledTonal(
                                    tooltip: 'Recalculer L × Prix/L',
                                    onPressed: _recalculateMontant,
                                    icon: const Icon(Icons.calculate_outlined),
                                  ),
                                ),
                              ],
                            ),
                            if (isManagerOrAdmin) ...[
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                initialValue: _statut,
                                decoration: const InputDecoration(
                                  labelText: 'Statut du bon',
                                  prefixIcon: Icon(Icons.verified_outlined),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'cree',
                                    child: Text('Créé'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'en_attente',
                                    child: Text('En attente de validation'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'valide',
                                    child: Text('Validé'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'rejete',
                                    child: Text('Rejeté'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) setState(() => _statut = v);
                                },
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: _saving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: Text(
                                _saving
                                    ? 'Enregistrement...'
                                    : (_isEdit
                                        ? 'Enregistrer les modifications'
                                        : 'Enregistrer le bon'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
