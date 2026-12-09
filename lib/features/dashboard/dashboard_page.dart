import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';

class DailyTotal {
  const DailyTotal(this.period, this.total);
  final String period;
  final double total;
}

class DashboardSnapshot {
  const DashboardSnapshot(this.invoices, this.total, this.tax, this.daily);
  final int invoices;
  final double total, tax;
  final List<DailyTotal> daily;

  factory DashboardSnapshot.fromJson(Map<String, dynamic> json) {
    if (json['ok'] != true ||
        json['resumen'] is! Map ||
        (json['por_dia'] != null && json['por_dia'] is! List)) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final summary = json['resumen'] as Map;
    final count = summary['facturas'];
    final total = summary['total'];
    final tax = summary['itbis'];
    if (count is! int ||
        count < 0 ||
        total is! num ||
        tax is! num ||
        !total.isFinite ||
        !tax.isFinite ||
        total < 0 ||
        tax < 0) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final days = <DailyTotal>[];
    for (final raw in (json['por_dia'] as List?) ?? const []) {
      if (raw is! Map ||
          raw['periodo'] is! String ||
          raw['total'] is! num ||
          !(raw['total'] as num).isFinite ||
          (raw['total'] as num) < 0) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      days.add(
        DailyTotal(raw['periodo'] as String, (raw['total'] as num).toDouble()),
      );
    }
    return DashboardSnapshot(count, total.toDouble(), tax.toDouble(), days);
  }
}

class DashboardRepository {
  const DashboardRepository(this.api);
  final PrivateApi api;
  Future<DashboardSnapshot> load() async => DashboardSnapshot.fromJson(
    await api.requestPrivate(method: 'GET', path: '/apix/estadisticas'),
  );
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.repository});
  final DashboardRepository? repository;
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late PrivateApi api;
  late DashboardRepository repository;
  DashboardSnapshot? snapshot;
  ApiFailure? failure;
  bool loading = false;
  int epoch = 0, generation = 0;

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    repository = widget.repository ?? DashboardRepository(api);
    epoch = api.sessionEpoch;
    api.addListener(_sessionChanged);
    _load();
  }

  void _sessionChanged() {
    if (api.canAccessPrivateArea && epoch == api.sessionEpoch) return;
    generation++;
    if (mounted) {
      setState(() {
        snapshot = null;
        failure = null;
        loading = false;
      });
    }
  }

  Future<void> _load() async {
    if (loading || !api.canAccessPrivateArea) return;
    final requestEpoch = api.sessionEpoch, requestGeneration = ++generation;
    setState(() {
      loading = true;
      failure = null;
    });
    try {
      final value = await repository.load();
      if (mounted &&
          api.canAccessPrivateArea &&
          api.sessionEpoch == requestEpoch &&
          generation == requestGeneration) {
        setState(() => snapshot = value);
      }
    } on ApiFailure catch (error) {
      if (mounted &&
          api.sessionEpoch == requestEpoch &&
          generation == requestGeneration) {
        setState(() => failure = error);
      }
    } finally {
      if (mounted &&
          api.sessionEpoch == requestEpoch &&
          generation == requestGeneration) {
        setState(() => loading = false);
      }
    }
  }

  @override
  void dispose() {
    generation++;
    api.removeListener(_sessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = snapshot;
    String money(num value) =>
        'RD\$ ${NumberFormat('#,##0.00', 'en_US').format(value)}';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text('Inicio', style: Theme.of(context).textTheme.headlineSmall),
        if (loading) const LinearProgressIndicator(),
        if (failure != null) ...[
          Text(
            failure!.kind == ApiFailureKind.rateLimited
                ? 'Demasiadas consultas. Espera antes de actualizar.'
                : 'No se pudieron cargar las estadísticas.',
          ),
          TextButton(
            onPressed: loading ? null : _load,
            child: const Text('Reintentar'),
          ),
        ],
        if (data != null) ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _Metric('Total facturado', money(data.total)),
              _Metric('ITBIS', money(data.tax)),
              _Metric('Facturas', '${data.invoices}'),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Facturación diaria',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (data.daily.isEmpty) const Text('No hay serie diaria disponible.'),
          if (data.daily.isNotEmpty)
            SizedBox(
              height: 230,
              child: BarChart(
                BarChartData(
                  maxY:
                      data.daily
                              .map((e) => e.total)
                              .reduce((a, b) => a > b ? a : b) ==
                          0
                      ? 1
                      : null,
                  titlesData: const FlTitlesData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    for (var i = 0; i < data.daily.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: data.daily[i].total,
                            color: Theme.of(context).colorScheme.primary,
                            width: 8,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          TextButton(
            onPressed: loading ? null : _load,
            child: const Text('Actualizar estadísticas'),
          ),
        ],
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );
}
