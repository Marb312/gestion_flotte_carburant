import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Pastille colorée indiquant le statut métier d'un bon de carburant.
class BonStatutBadge extends StatelessWidget {
  const BonStatutBadge({super.key, required this.statut});

  final String statut;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (statut) {
      'valide' => ('Validé', AppTheme.success, Icons.check_circle_outline),
      'rejete' => ('Rejeté', AppTheme.danger, Icons.cancel_outlined),
      'cree' => ('Créé', AppTheme.info, Icons.receipt_long_outlined),
      _ => ('En attente', AppTheme.warning, Icons.hourglass_bottom_rounded),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pastille affichant l'état de synchronisation SQLite <-> API REST.
class SyncStatutBadge extends StatelessWidget {
  const SyncStatutBadge({super.key, required this.statutSync});

  final String statutSync;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (statutSync) {
      'synchronise' => ('Synchronisé', AppTheme.success, Icons.cloud_done_outlined),
      'erreur' => ('Erreur sync', AppTheme.danger, Icons.cloud_off_outlined),
      _ => ('Local', AppTheme.warning, Icons.cloud_upload_outlined),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pastille d'état d'un véhicule (actif, maintenance, immobilisé).
class VehiculeEtatBadge extends StatelessWidget {
  const VehiculeEtatBadge({super.key, required this.etat});

  final String etat;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (etat) {
      'actif' => ('Actif', AppTheme.success),
      'maintenance' => ('Maintenance', AppTheme.warning),
      'immobilise' => ('Immobilisé', AppTheme.danger),
      _ => (etat, AppTheme.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Pastille de rôle utilisateur (Gestionnaire, Conducteur, Admin, Agent de station).
class RoleBadge extends StatelessWidget {
  const RoleBadge({
    super.key,
    required this.role,
    required this.label,
    this.onDark = false,
  });

  final String role;
  final String label;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final color = switch (role) {
      'administrateur' => const Color(0xFF7D3C98),
      'gestionnaire' => AppTheme.primary,
      'agent_station' => AppTheme.secondary,
      _ => AppTheme.success,
    };

    final bg = onDark
        ? Colors.white.withValues(alpha: 0.22)
        : color.withValues(alpha: 0.12);
    final fg = onDark ? Colors.white : color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
