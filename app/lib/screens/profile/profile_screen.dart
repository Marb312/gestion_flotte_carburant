import 'package:material_ui/material_ui.dart';

import '../../components/api_settings_dialog.dart';
import '../../components/app_theme.dart';
import '../../components/status_badges.dart';
import '../../database/database_helper.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/sync_service.dart';
import '../auth/login_screen.dart';

/// Écran de profil utilisateur, état de la synchronisation, configuration API REST et déconnexion.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.refreshSignal,
    required this.onSyncCompleted,
  });

  final int refreshSignal;
  final VoidCallback onSyncCompleted;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _unsyncedCount = 0;
  bool _syncing = false;
  String? _lastReport;
  bool _lastSuccess = true;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadCount();
    }
  }

  Future<void> _loadCount() async {
    final c = await DatabaseHelper.instance.getUnsyncedCount();
    if (!mounted) return;
    setState(() => _unsyncedCount = c);
  }

  Future<bool> _authenticateForJwt() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return false;

    final pwdController = TextEditingController();
    final pwd = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Obtenir un jeton JWT'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Confirmez le mot de passe de ${user.email} pour vous authentifier sur ${ApiService.instance.baseUrl} :',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pwdController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mot de passe',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(pwdController.text),
            child: const Text('Connecter & Sync'),
          ),
        ],
      ),
    );
    pwdController.dispose();

    if (pwd == null || pwd.isEmpty) return false;

    try {
      final res = await AuthService.instance.login(
        email: user.email,
        password: pwd,
      );
      if (res.isOffline) {
        if (mounted) {
          setState(() {
            _lastSuccess = false;
            _lastReport =
                'Serveur API toujours injoignable (${ApiService.instance.baseUrl}). Vérifiez l’IP et que « npm start » est lancé.';
          });
        }
        return false;
      }
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _lastSuccess = false;
          _lastReport = e.message;
        });
      }
      return false;
    }
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    if (ApiService.instance.token == null || ApiService.instance.token!.isEmpty) {
      setState(() => _syncing = false);
      final ok = await _authenticateForJwt();
      if (!ok || !mounted) return;
      setState(() => _syncing = true);
    }

    final report = await SyncService.instance.synchronize();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _lastReport = report.message;
      _lastSuccess = report.success;
    });
    await _loadCount();
    widget.onSyncCompleted();
  }

  Future<void> _configureApi() async {
    final changed = await ApiSettingsDialog.show(context);
    if (changed == true && mounted) {
      setState(() {});
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Souhaitez-vous fermer votre session ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await AuthService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.14),
                  child: const Icon(
                    Icons.person,
                    size: 32,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.nomComplet ?? 'Utilisateur',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.email ?? '',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (user != null)
                        RoleBadge(role: user.role, label: user.roleLabel),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Synchronisation & API REST',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    AuthService.instance.isOfflineSession
                        ? Icons.cloud_off_outlined
                        : Icons.verified_user_outlined,
                    color: AuthService.instance.isOfflineSession
                        ? AppTheme.warning
                        : AppTheme.success,
                  ),
                  title: Text(
                    AuthService.instance.isOfflineSession
                        ? 'Session hors ligne (SQLite)'
                        : 'Session connectée (JWT actif)',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '$_unsyncedCount bon(s) en attente de synchronisation',
                  ),
                ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.dns_outlined,
                      color: AppTheme.primary),
                  title: const Text('URL du serveur API'),
                  subtitle: Text(ApiService.instance.baseUrl),
                  trailing: TextButton(
                    onPressed: _configureApi,
                    child: const Text('Modifier'),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _syncing ? null : _syncNow,
                  icon: _syncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.sync),
                  label: Text(
                    _syncing
                        ? 'Synchronisation...'
                        : 'Synchroniser maintenant',
                  ),
                ),
                if (_lastReport != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_lastSuccess ? AppTheme.success : AppTheme.warning)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _lastReport!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color:
                            _lastSuccess ? AppTheme.success : AppTheme.warning,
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

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'À propos',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'FleetFuel UIDT v1.0.0\n'
                  'Université Iba Der Thiam de Thiès • UFR/SET\n'
                  'Examen Développement Mobile (Flutter) 2026-2027',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        OutlinedButton.icon(
          onPressed: _logout,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.danger,
            side: const BorderSide(color: AppTheme.danger),
          ),
          icon: const Icon(Icons.logout),
          label: const Text('Déconnexion'),
        ),
      ],
    );
  }
}
