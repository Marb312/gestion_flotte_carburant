import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../components/app_theme.dart';
import '../../components/kpi_card.dart';
import '../../components/status_badges.dart';
import '../../services/auth_service.dart';
import '../../services/stats_service.dart';

/// Tableau de bord : indicateurs clés, statuts des bons, graphiques fl_chart et consommation L/100 km.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.onSyncPressed,
    required this.refreshSignal,
  });

  final VoidCallback onSyncPressed;
  final int refreshSignal;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardStats? _stats;
  bool _loading = true;
  String? _error;
  bool _pieByStation = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = AuthService.instance.currentUser;
      final onlyDriverId =
          (user != null && user.isConducteur) ? user.conducteurId : null;
      final stats = await StatsService.compute(onlyConducteurId: onlyDriverId);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger les statistiques : $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: ErrorBanner(message: _error!, onRetry: _load),
      );
    }

    final stats = _stats!;
    final pieData = _pieByStation
        ? stats.depensesParStation
        : stats.depensesParCarburant;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        children: [
          // Bandeau utilisateur & statut de synchronisation
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primary, AppTheme.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      child: Text(
                        user == null
                            ? '?'
                            : '${user.prenom.isNotEmpty ? user.prenom[0] : ''}${user.nom.isNotEmpty ? user.nom[0] : ''}'
                                .toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bonjour, ${user?.prenom ?? 'Utilisateur'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (user != null)
                            RoleBadge(
                              role: user.role,
                              label: user.roleLabel,
                              onDark: true,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AuthService.instance.isOfflineSession
                            ? Icons.cloud_off
                            : Icons.cloud_done,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          stats.unsyncedCount == 0
                              ? 'Toutes les données sont synchronisées'
                              : '${stats.unsyncedCount} bon(s) local(aux) en attente de sync',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.onSyncPressed,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text('Sync'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Grille KPI
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              KpiCard(
                icon: Icons.directions_car_outlined,
                title: 'Véhicules actifs',
                value: '${stats.vehiculesActifs} / ${stats.totalVehicules}',
                subtitle: 'Flotte enregistrée',
                color: AppTheme.primary,
              ),
              KpiCard(
                icon: Icons.people_outline,
                title: 'Conducteurs',
                value: '${stats.totalConducteurs}',
                subtitle: 'Chauffeurs actifs',
                color: AppTheme.info,
              ),
              KpiCard(
                icon: Icons.water_drop_outlined,
                title: 'Total litres',
                value: AppFormat.formatLitres(stats.totalLitres),
                subtitle: 'Hors bons rejetés',
                color: AppTheme.secondary,
              ),
              KpiCard(
                icon: Icons.payments_outlined,
                title: 'Dépenses du mois',
                value: AppFormat.formatFcfa(stats.depensesMoisFcfa),
                subtitle: 'Total : ${AppFormat.formatFcfa(stats.depensesTotalesFcfa)}',
                color: AppTheme.success,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Répartition par statut
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pleins par statut',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _StatusCountChip(
                        label: 'Créés',
                        count: stats.bonsCrees,
                        color: AppTheme.info,
                      ),
                      const SizedBox(width: 8),
                      _StatusCountChip(
                        label: 'Attente',
                        count: stats.bonsEnAttente,
                        color: AppTheme.warning,
                      ),
                      const SizedBox(width: 8),
                      _StatusCountChip(
                        label: 'Validés',
                        count: stats.bonsValides,
                        color: AppTheme.success,
                      ),
                      const SizedBox(width: 8),
                      _StatusCountChip(
                        label: 'Rejetés',
                        count: stats.bonsRejetes,
                        color: AppTheme.danger,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Graphique barres dépenses mensuelles (fl_chart bonus)
          if (stats.depensesParMois.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.bar_chart, color: AppTheme.primary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Dépenses par mois (kFCFA)',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 200,
                      child: _MonthlyBarChart(data: stats.depensesParMois),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Graphique circulaire station / type de carburant (fl_chart bonus)
          if (pieData.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.pie_chart_outline,
                            color: AppTheme.secondary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Répartition des dépenses',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Par station')),
                          ButtonSegment(
                              value: false, label: Text('Par carburant')),
                        ],
                        selected: {_pieByStation},
                        onSelectionChanged: (s) {
                          setState(() => _pieByStation = s.first);
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    _DistributionPieChart(data: pieData),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Consommation moyenne par véhicule (L/100 km)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.speed_outlined,
                          color: AppTheme.primary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Consommation moyenne (L/100 km)',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (stats.consommations.isEmpty)
                    const Text(
                      'Aucun plein enregistré pour calculer la consommation.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    )
                  else
                    ...stats.consommations.map(
                      (c) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor:
                              AppTheme.primary.withValues(alpha: 0.1),
                          child: const Icon(
                            Icons.local_shipping_outlined,
                            color: AppTheme.primary,
                            size: 18,
                          ),
                        ),
                        title: Text(
                          '${c.immatriculation} • ${c.marqueModele}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: Text(
                          '${AppFormat.formatLitres(c.litresTotal)} cumulés'
                          '${c.distanceKm > 0 ? ' • ${AppFormat.formatKm(c.distanceKm)} parcourus' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (c.litresPar100Km != null
                                    ? AppTheme.secondary
                                    : Colors.grey)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            c.litresPar100Km != null
                                ? '${c.litresPar100Km!.toStringAsFixed(1)} L/100'
                                : 'N/A',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: c.litresPar100Km != null
                                  ? AppTheme.secondary
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCountChip extends StatelessWidget {
  const _StatusCountChip({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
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
      ),
    );
  }
}

class _MonthlyBarChart extends StatelessWidget {
  const _MonthlyBarChart({required this.data});

  final Map<String, double> data;

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList();
    final maxVal = entries
        .map((e) => e.value / 1000.0)
        .fold<double>(10, (prev, v) => v > prev ? v : prev);

    return BarChart(
      BarChartData(
        maxY: maxVal * 1.25,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: Colors.grey.shade200, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  '${value.round()}k',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= entries.length) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    AppFormat.formatMonthLabel(entries[idx].key),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (int i = 0; i < entries.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: entries[i].value / 1000.0,
                  width: 28,
                  color: i == entries.length - 1
                      ? AppTheme.secondary
                      : AppTheme.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DistributionPieChart extends StatelessWidget {
  const _DistributionPieChart({required this.data});

  final Map<String, double> data;

  static const List<Color> _palette = [
    AppTheme.primary,
    AppTheme.secondary,
    AppTheme.success,
    AppTheme.info,
    Color(0xFF8E44AD),
    Color(0xFF16A085),
  ];

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<double>(0, (sum, e) => sum + e.value);

    return Column(
      children: [
        SizedBox(
          height: 170,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 40,
              sectionsSpace: 2,
              sections: [
                for (int i = 0; i < entries.length; i++)
                  PieChartSectionData(
                    value: entries[i].value,
                    color: _palette[i % _palette.length],
                    radius: 48,
                    title: total > 0
                        ? '${((entries[i].value / total) * 100).round()}%'
                        : '',
                    titleStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (int i = 0; i < entries.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _palette[i % _palette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${entries[i].key} (${AppFormat.formatFcfa(entries[i].value)})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
