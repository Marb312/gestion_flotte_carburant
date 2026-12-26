import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/conducteur_model.dart';
import '../../models/vehicule_model.dart';

/// Formulaire CRUD pour créer ou modifier un véhicule et affecter un conducteur.
class VehiculeFormScreen extends StatefulWidget {
  const VehiculeFormScreen({super.key, this.vehicule});

  final VehiculeModel? vehicule;

  @override
  State<VehiculeFormScreen> createState() => _VehiculeFormScreenState();
}

class _VehiculeFormScreenState extends State<VehiculeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _plaqueController;
  late final TextEditingController _marqueController;
  late final TextEditingController _capaciteController;
  late final TextEditingController _kmController;

  late String _type;
  late String _carburant;
  late String _etat;
  int? _conducteurId;
  List<ConducteurModel> _conducteurs = [];
  bool _saving = false;

  bool get _isEdit => widget.vehicule != null;

  @override
  void initState() {
    super.initState();
    final v = widget.vehicule;
    _plaqueController = TextEditingController(text: v?.immatriculation ?? '');
    _marqueController = TextEditingController(text: v?.marqueModele ?? '');
    _capaciteController = TextEditingController(
      text: v != null ? v.capaciteReservoir.toStringAsFixed(0) : '',
    );
    _kmController = TextEditingController(
      text: v != null ? v.kilometrage.toString() : '0',
    );
    _type = v?.type ?? 'voiture';
    _carburant = v?.carburant ?? 'Gasoil';
    _etat = v?.etat ?? 'actif';
    _conducteurId = v?.conducteurId;
    _loadConducteurs();
  }

  Future<void> _loadConducteurs() async {
    final list = await DatabaseHelper.instance.getConducteurs();
    if (!mounted) return;
    setState(() => _conducteurs = list);
  }

  @override
  void dispose() {
    _plaqueController.dispose();
    _marqueController.dispose();
    _capaciteController.dispose();
    _kmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final model = VehiculeModel(
        id: widget.vehicule?.id,
        immatriculation: _plaqueController.text.trim().toUpperCase(),
        marqueModele: _marqueController.text.trim(),
        type: _type,
        carburant: _carburant,
        capaciteReservoir: double.parse(
          _capaciteController.text.trim().replaceAll(',', '.'),
        ),
        kilometrage: int.parse(_kmController.text.trim()),
        etat: _etat,
        conducteurId: _conducteurId,
      );

      if (_isEdit) {
        await DatabaseHelper.instance.updateVehicule(model);
      } else {
        await DatabaseHelper.instance.insertVehicule(model);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().contains('UNIQUE')
          ? 'Cette immatriculation existe déjà.'
          : 'Erreur : $e';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppTheme.danger),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Modifier le véhicule' : 'Nouveau véhicule'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _plaqueController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Immatriculation (unique) *',
                      hintText: 'DK-4521-AB',
                      prefixIcon: Icon(Icons.pin_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'L’immatriculation est obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _marqueController,
                    decoration: const InputDecoration(
                      labelText: 'Marque et modèle *',
                      hintText: 'Toyota Hilux',
                      prefixIcon: Icon(Icons.directions_car_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'La marque et le modèle sont obligatoires.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(
                      labelText: 'Type de véhicule *',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'voiture', child: Text('Voiture')),
                      DropdownMenuItem(
                        value: 'camionnette',
                        child: Text('Camionnette'),
                      ),
                      DropdownMenuItem(value: 'camion', child: Text('Camion')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _type = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _carburant,
                    decoration: const InputDecoration(
                      labelText: 'Carburant compatible *',
                      prefixIcon: Icon(Icons.local_gas_station_outlined),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Gasoil', child: Text('Gasoil')),
                      DropdownMenuItem(
                        value: 'Super sans plomb',
                        child: Text('Super sans plomb'),
                      ),
                      DropdownMenuItem(value: 'Autre', child: Text('Autre')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _carburant = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _capaciteController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Réservoir (L) *',
                          ),
                          validator: (v) {
                            final d =
                                double.tryParse((v ?? '').replaceAll(',', '.'));
                            if (d == null || d <= 0) return 'Invalide';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _kmController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Kilométrage *',
                          ),
                          validator: (v) {
                            final i = int.tryParse(v ?? '');
                            if (i == null || i < 0) return 'Invalide';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _etat,
                    decoration: const InputDecoration(
                      labelText: 'État du véhicule *',
                      prefixIcon: Icon(Icons.build_circle_outlined),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'actif', child: Text('Actif')),
                      DropdownMenuItem(
                        value: 'maintenance',
                        child: Text('En maintenance'),
                      ),
                      DropdownMenuItem(
                        value: 'immobilise',
                        child: Text('Immobilisé'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _etat = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: _conducteurs.any((c) => c.id == _conducteurId)
                        ? _conducteurId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Conducteur affecté',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('— Aucun conducteur affecté —'),
                      ),
                      ..._conducteurs.map(
                        (c) => DropdownMenuItem<int?>(
                          value: c.id,
                          child: Text(c.nomComplet),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _conducteurId = v),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Enregistrement...' : 'Enregistrer'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
