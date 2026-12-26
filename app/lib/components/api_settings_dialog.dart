import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'app_theme.dart';

/// Boîte de dialogue pour configurer et tester l'URL de l'API REST distante.
class ApiSettingsDialog extends StatefulWidget {
  const ApiSettingsDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => const ApiSettingsDialog(),
    );
  }

  @override
  State<ApiSettingsDialog> createState() => _ApiSettingsDialogState();
}

class _ApiSettingsDialogState extends State<ApiSettingsDialog> {
  late final TextEditingController _urlController;
  bool _testing = false;
  String? _statusMessage;
  bool _statusOk = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: ApiService.instance.baseUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  String? _validateUrl(String url) {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return 'L’URL doit commencer par http:// ou https://';
    }
    if (url.contains('<') || url.contains('>')) {
      return 'Remplacez <IP-PC> par la vraie adresse IPv4 de votre ordinateur (ex : http://192.168.1.84:3000/api).';
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      return 'URL invalide. Exemple : http://192.168.1.84:3000/api';
    }
    return null;
  }

  Future<void> _testConnection() async {
    final url = _urlController.text.trim();
    final err = _validateUrl(url);
    if (err != null) {
      setState(() {
        _statusOk = false;
        _statusMessage = err;
      });
      return;
    }

    setState(() {
      _testing = true;
      _statusMessage = null;
    });

    await ApiService.instance.setBaseUrl(url);
    final ok = await ApiService.instance.ping();

    if (!mounted) return;
    setState(() {
      _testing = false;
      _statusOk = ok;
      _statusMessage = ok
          ? 'Connexion réussie à l’API REST !'
          : 'Serveur injoignable. Vérifiez que « npm start » tourne sur le PC, que le téléphone est sur le même Wi-Fi et que le port 3000 est autorisé.';
    });
  }

  Future<void> _save() async {
    final url = _urlController.text.trim();
    final err = _validateUrl(url);
    if (err != null) {
      setState(() {
        _statusOk = false;
        _statusMessage = err;
      });
      return;
    }
    await ApiService.instance.setBaseUrl(url);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.dns_outlined, color: AppTheme.primary),
          SizedBox(width: 8),
          Expanded(child: Text('Serveur API REST')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Indiquez l’URL réelle de l’API Node.js :\n'
              '• Téléphone physique (Wi-Fi) : http://192.168.1.84:3000/api\n'
              '• Émulateur Android : http://10.0.2.2:3000/api',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ActionChip(
                  label: const Text('PC Wi-Fi (192.168.1.84)'),
                  onPressed: () {
                    setState(() {
                      _urlController.text = 'http://192.168.1.84:3000/api';
                      _statusMessage = null;
                    });
                  },
                ),
                ActionChip(
                  label: const Text('Émulateur (10.0.2.2)'),
                  onPressed: () {
                    setState(() {
                      _urlController.text = 'http://10.0.2.2:3000/api';
                      _statusMessage = null;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'URL de base de l’API',
                hintText: 'http://192.168.1.84:3000/api',
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _testing ? null : _testConnection,
                icon: _testing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_tethering),
                label: Text(_testing ? 'Test en cours...' : 'Tester la connexion'),
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (_statusOk ? AppTheme.success : AppTheme.danger)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _statusOk ? AppTheme.success : AppTheme.danger,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
