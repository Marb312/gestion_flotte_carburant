import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/kpi_card.dart';
import '../../database/database_helper.dart';
import '../../models/conducteur_model.dart';
import 'conducteur_form_screen.dart';

/// Liste des conducteurs avec recherche et opérations CRUD.
class ConducteursListScreen extends StatefulWidget {
  const ConducteursListScreen({
    super.key,
    required this.refreshSignal,
    required this.onDataChanged,
  });

  final int refreshSignal;
  final VoidCallback onDataChanged;

  @override
  State<ConducteursListScreen> createState() => _ConducteursListScreenState();
}

class _ConducteursListScreenState extends State<ConducteursListScreen> {
  List<ConducteurModel> _conducteurs = [];
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ConducteursListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await DatabaseHelper.instance.getConducteurs(query: _search);
    if (!mounted) return;
    setState(() {
      _conducteurs = list;
      _loading = false;
    });
  }

  Future<void> _openForm([ConducteurModel? conducteur]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ConducteurFormScreen(conducteur: conducteur),
      ),
    );
    if (saved == true) {
      await _load();
      widget.onDataChanged();
    }
  }

  Future<void> _delete(ConducteurModel c) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Supprimer ce conducteur ?'),
        content: Text('Voulez-vous supprimer ${c.nomComplet} ?'),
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
      await DatabaseHelper.instance.deleteConducteur(c.id!);
      await _load();
      widget.onDataChanged();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Rechercher nom, téléphone, email, permis...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) {
                _search = v;
                _load();
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _conducteurs.isEmpty
                    ? EmptyStateView(
                        icon: Icons.people_outline,
                        title: 'Aucun conducteur trouvé',
                        subtitle:
                            'Ajoutez des conducteurs pour les affecter aux véhicules.',
                        actionLabel: 'Ajouter un conducteur',
                        onAction: () => _openForm(),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                          itemCount: _conducteurs.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final c = _conducteurs[index];
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      AppTheme.info.withValues(alpha: 0.14),
                                  child: Text(
                                    '${c.prenom.isNotEmpty ? c.prenom[0] : ''}${c.nom.isNotEmpty ? c.nom[0] : ''}'
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: AppTheme.info,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  c.nomComplet,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  'Tél : ${c.telephone}'
                                  '${c.email.isNotEmpty ? '\n${c.email}' : ''}'
                                  '${c.numeroPermis.isNotEmpty ? '\nPermis : ${c.numeroPermis}' : ''}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _openForm(c);
                                    } else if (value == 'delete') {
                                      _delete(c);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Modifier'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        'Supprimer',
                                        style:
                                            TextStyle(color: AppTheme.danger),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_conducteur_fab',
        onPressed: () => _openForm(),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Conducteur'),
      ),
    );
  }
}
