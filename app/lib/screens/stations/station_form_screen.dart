import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/station_model.dart';

/// Formulaire d'ajout / modification d'une station-service.
class StationFormScreen extends StatefulWidget {
  const StationFormScreen({super.key, this.station});

  final StationModel? station;

  @override
  State<StationFormScreen> createState() => _StationFormScreenState();
}

class _StationFormScreenState extends State<StationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomController;
  late final TextEditingController _villeController;
  late final TextEditingController _adresseController;
  late final TextEditingController _carburantsController;
  late final TextEditingController _contactController;
  late bool _actif;
  bool _saving = false;

  bool get _isEdit => widget.station != null;

  @override
  void initState() {
    super.initState();
    final s = widget.station;
    _nomController = TextEditingController(text: s?.nom ?? '');
    _villeController = TextEditingController(text: s?.ville ?? '');
    _adresseController = TextEditingController(text: s?.adresse ?? '');
    _carburantsController =
        TextEditingController(text: s?.carburants ?? 'Gasoil, Super');
    _contactController = TextEditingController(text: s?.contact ?? '');
    _actif = s?.actif ?? true;
  }

  @override
  void dispose() {
    _nomController.dispose();
    _villeController.dispose();
    _adresseController.dispose();
    _carburantsController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final model = StationModel(
        id: widget.station?.id,
        nom: _nomController.text,
        ville: _villeController.text,
        adresse: _adresseController.text,
        carburants: _carburantsController.text,
        contact: _contactController.text,
        actif: _actif,
      );
      if (_isEdit) {
        await DatabaseHelper.instance.updateStation(model);
      } else {
        await DatabaseHelper.instance.insertStation(model);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur d’enregistrement : $e'),
          backgroundColor: AppTheme.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Modifier la station' : 'Nouvelle station'),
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
                    controller: _nomController,
                    decoration: const InputDecoration(
                      labelText: 'Nom de la station *',
                      prefixIcon: Icon(Icons.local_gas_station_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Le nom est obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _villeController,
                    decoration: const InputDecoration(
                      labelText: 'Ville *',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'La ville est obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _adresseController,
                    decoration: const InputDecoration(
                      labelText: 'Adresse / localisation *',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'L’adresse est obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _carburantsController,
                    decoration: const InputDecoration(
                      labelText: 'Carburants disponibles',
                      hintText: 'Gasoil, Super',
                      prefixIcon: Icon(Icons.water_drop_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _contactController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Contact / téléphone',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Station active'),
                    subtitle: const Text(
                      'Les stations désactivées ne sont plus proposées par défaut.',
                    ),
                    value: _actif,
                    onChanged: (v) => setState(() => _actif = v),
                  ),
                  const SizedBox(height: 16),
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
