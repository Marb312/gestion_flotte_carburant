import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../database/database_helper.dart';
import '../../models/conducteur_model.dart';
import '../../services/validation_service.dart';

/// Formulaire CRUD d'ajout / modification d'un conducteur.
class ConducteurFormScreen extends StatefulWidget {
  const ConducteurFormScreen({super.key, this.conducteur});

  final ConducteurModel? conducteur;

  @override
  State<ConducteurFormScreen> createState() => _ConducteurFormScreenState();
}

class _ConducteurFormScreenState extends State<ConducteurFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _prenomController;
  late final TextEditingController _nomController;
  late final TextEditingController _telephoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _permisController;
  bool _saving = false;

  bool get _isEdit => widget.conducteur != null;

  @override
  void initState() {
    super.initState();
    final c = widget.conducteur;
    _prenomController = TextEditingController(text: c?.prenom ?? '');
    _nomController = TextEditingController(text: c?.nom ?? '');
    _telephoneController = TextEditingController(text: c?.telephone ?? '');
    _emailController = TextEditingController(text: c?.email ?? '');
    _permisController = TextEditingController(text: c?.numeroPermis ?? '');
  }

  @override
  void dispose() {
    _prenomController.dispose();
    _nomController.dispose();
    _telephoneController.dispose();
    _emailController.dispose();
    _permisController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final model = ConducteurModel(
        id: widget.conducteur?.id,
        prenom: _prenomController.text,
        nom: _nomController.text,
        telephone: _telephoneController.text,
        email: _emailController.text,
        numeroPermis: _permisController.text,
      );
      if (_isEdit) {
        await DatabaseHelper.instance.updateConducteur(model);
      } else {
        await DatabaseHelper.instance.insertConducteur(model);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur : $e'),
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
        title: Text(_isEdit ? 'Modifier le conducteur' : 'Nouveau conducteur'),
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
                    controller: _prenomController,
                    decoration: const InputDecoration(
                      labelText: 'Prénom *',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Le prénom est obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nomController,
                    decoration: const InputDecoration(
                      labelText: 'Nom *',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Le nom est obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _telephoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone *',
                      hintText: '77 100 10 01',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Le téléphone est obligatoire.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (v) {
                      if (v != null &&
                          v.trim().isNotEmpty &&
                          !ValidationService.isValidEmail(v)) {
                        return 'Format d’email invalide.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _permisController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Numéro de permis (facultatif)',
                      hintText: 'SN-TH-2019-00142',
                      prefixIcon: Icon(Icons.credit_card_outlined),
                    ),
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
