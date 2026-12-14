import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import 'config_screen.dart';
import 'driver_monitor_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';
import 'sos_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.user, required this.onLogout});

  final User user;
  final VoidCallback onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.user.rol == 'admin';
    final pages = <Widget>[
      isAdmin
          ? AdminMonitorScreen(onLogout: widget.onLogout)
          : DriverMonitorScreen(user: widget.user),
      HistoryScreen(user: widget.user),
      if (!isAdmin) const SosScreen(),
      const ConfigScreen(),
      ProfileScreen(user: widget.user, onLogout: widget.onLogout),
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(icon: Icon(Icons.radar), label: 'Monitoreo'),
      const NavigationDestination(icon: Icon(Icons.history), label: 'Historial'),
      if (!isAdmin) const NavigationDestination(icon: Icon(Icons.sos), label: 'SOS'),
      const NavigationDestination(icon: Icon(Icons.tune), label: 'Config'),
      const NavigationDestination(icon: Icon(Icons.person), label: 'Perfil'),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.danger.withValues(alpha: 0.18),
          selectedIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
          destinations: destinations,
        ),
      ),
    );
  }
}

class AdminMonitorScreen extends StatefulWidget {
  const AdminMonitorScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<AdminMonitorScreen> createState() => _AdminMonitorScreenState();
}

class _AdminMonitorScreenState extends State<AdminMonitorScreen> {
  final ApiClient _api = ApiClient();
  final List<Vehicle> _vehicles = [];
  final List<Map<String, dynamic>> _alerts = [];
  Timer? _timer;
  bool _loading = true;
  bool _requestActive = false;
  bool _alarmOn = false;
  String? _error;
  AppConfig? _config;
  int? _acknowledging;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (_requestActive) return;
    _requestActive = true;
    try {
      final values = await Future.wait([
        _api.vehicles(),
        _api.activeAlerts(),
        _api.config(),
      ]);
      if (!mounted) return;
      final alerts = (values[1] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList();
      setState(() {
        _vehicles
          ..clear()
          ..addAll((values[0] as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .map(Vehicle.fromJson));
        _alerts
          ..clear()
          ..addAll(alerts);
        _config = AppConfig.fromJson(values[2] as Map<String, dynamic>);
        _loading = false;
        _error = null;
      });
      _syncAlarm(alerts.isNotEmpty);
    } catch (error) {
      if (mounted) {
        setState(() {
          if (!quiet || _vehicles.isEmpty) _error = error.toString();
          _loading = false;
        });
      }
    } finally {
      _requestActive = false;
    }
  }

  void _syncAlarm(bool active) {
    final enabled = _config?.alertaSonora == true || _config?.alertaVibracion == true;
    final shouldAlarm = active && enabled;
    if (_alarmOn == shouldAlarm) return;
    setState(() => _alarmOn = shouldAlarm);
    if (shouldAlarm) _playAlarm();
  }

  void _playAlarm() {
    Timer(const Duration(seconds: 2), () {
      if (!mounted || !_alarmOn) return;
      if (_config?.alertaSonora == true) SystemSound.play(SystemSoundType.alert);
      if (_config?.alertaVibracion == true) HapticFeedback.heavyImpact();
      _playAlarm();
    });
  }

  Future<void> _acknowledge(Map<String, dynamic> alert) async {
    final id = int.tryParse(alert['id']?.toString() ?? '');
    if (id == null) return;
    setState(() => _acknowledging = id);
    try {
      await _api.acknowledgeAlert(id);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo confirmar la alerta: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _acknowledging = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.danger));
    }
    if (_error != null && _vehicles.isEmpty) {
      return _MonitorError(message: _error!, onRetry: _load);
    }
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.shield_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('SmartRoad SOS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text('Centro de control · ${_vehicles.length} vehículos', style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                    ],
                  ),
                ),
                Icon(Icons.circle, color: _error == null ? AppColors.success : AppColors.danger, size: 9),
                const SizedBox(width: 4),
                Text(_error == null ? 'EN VIVO' : 'AVISO', style: TextStyle(color: _error == null ? AppColors.success : AppColors.danger, fontSize: 10, fontWeight: FontWeight.w700)),
                IconButton(tooltip: 'Cerrar sesión', onPressed: widget.onLogout, icon: const Icon(Icons.logout, size: 20, color: AppColors.faint)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: AppColors.danger,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    _MessageCard(message: 'No se pudo actualizar: $_error'),
                  if (_alerts.isNotEmpty) ...[
                    const Text('Alertas activas', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    ..._alerts.map((alert) {
                      final id = int.tryParse(alert['id']?.toString() ?? '');
                      return _AlertCard(
                        alert: alert,
                        busy: id != null && _acknowledging == id,
                        onAcknowledge: () => _acknowledge(alert),
                      );
                    }),
                    const SizedBox(height: 14),
                  ],
                  Row(
                    children: [
                      const Expanded(child: Text('Flota', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                      IconButton(tooltip: 'Actualizar', onPressed: _load, icon: const Icon(Icons.refresh)),
                    ],
                  ),
                  if (_vehicles.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Text('No hay vehículos registrados en la flota.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.faint)),
                    )
                  else
                    ..._vehicles.map((vehicle) => _VehicleCard(vehicle: vehicle)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonitorError extends StatelessWidget {
  const _MonitorError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off, color: AppColors.dangerBright, size: 42),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: const Text('Reintentar')),
            ]),
          ),
        ),
      );
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final color = riskColor(vehicle.riesgo);
    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.16),
          child: Icon(vehicle.riesgo == 'CRITICO' ? Icons.warning_rounded : Icons.local_shipping, color: color),
        ),
        title: Text('${vehicle.codigo} · ${vehicle.placa}', style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${vehicle.conductor ?? 'Sin conductor'} · ${vehicle.estado} · ${vehicle.velocidad} km/h'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(vehicle.riesgo, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900)),
            Text('${vehicle.bateria.toStringAsFixed(0)}%', style: const TextStyle(color: AppColors.faint, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.busy, required this.onAcknowledge});

  final Map<String, dynamic> alert;
  final bool busy;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) => Card(
        color: AppColors.danger.withValues(alpha: 0.12),
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${alert['tipo'] ?? 'ALERTA'} · ${alert['vehiculo_codigo'] ?? ''}', style: const TextStyle(color: AppColors.dangerBright, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(alert['descripcion']?.toString() ?? 'Alerta crítica activa', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : onAcknowledge,
                icon: busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check),
                label: const Text('Atendida'),
              ),
            ),
          ]),
        ),
      );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
        color: AppColors.danger.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(message, style: const TextStyle(color: AppColors.dangerBright, fontSize: 12)),
        ),
      );
}
