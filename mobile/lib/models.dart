num? jsonNum(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value.trim());
  return null;
}

bool jsonBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1';
  }
  return false;
}

class User {
  final int id;
  final String nombre;
  final String email;
  final String rol;

  const User(
      {required this.id,
      required this.nombre,
      required this.email,
      required this.rol});

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
        nombre: json['nombre'] as String? ?? 'Operador',
        email: json['email'] as String? ?? '',
        rol: json['rol'] as String? ?? 'conductor',
      );
}

class DriverProfile {
  final String nombre;
  final String email;
  final String documento;
  final String licencia;
  final String telefono;
  final String empresa;
  final String placa;
  final String tipoVehiculo;
  final String tipoSangre;
  final String verificacionEstado;
  final int? modeloVehiculo;
  final double fatigaActual;
  final String riesgo;
  final double jornadaHoras;
  final double kilometros;

  const DriverProfile({
    required this.nombre,
    required this.email,
    required this.documento,
    required this.licencia,
    required this.telefono,
    required this.empresa,
    required this.placa,
    required this.tipoVehiculo,
    required this.tipoSangre,
    required this.verificacionEstado,
    required this.modeloVehiculo,
    required this.fatigaActual,
    required this.riesgo,
    required this.jornadaHoras,
    required this.kilometros,
  });

  factory DriverProfile.fromJson(Map<String, dynamic> json) => DriverProfile(
        nombre: json['nombre'] as String? ?? '',
        email: json['email'] as String? ?? '',
        documento: json['documento'] as String? ?? '',
        licencia: json['licencia'] as String? ?? '',
        telefono: json['telefono'] as String? ?? '',
        empresa: json['empresa'] as String? ?? '',
        placa: json['placa'] as String? ?? '',
        tipoVehiculo: json['tipo_vehiculo'] as String? ?? '',
        tipoSangre: json['tipo_sangre'] as String? ?? '',
        verificacionEstado:
            json['verificacion_estado'] as String? ?? 'PENDIENTE',
        modeloVehiculo: jsonNum(json['modelo_vehiculo'])?.toInt(),
        fatigaActual: jsonNum(json['fatiga_actual'])?.toDouble() ?? 0,
        riesgo: json['riesgo'] as String? ?? 'BAJO',
        jornadaHoras: jsonNum(json['jornada_horas'])?.toDouble() ?? 0,
        kilometros: jsonNum(json['kilometros'])?.toDouble() ?? 0,
      );
}

class Vehicle {
  final int id;
  final String codigo;
  final String nombre;
  final String placa;
  final String tipo;
  final String? conductor;
  final String ruta;
  final String estado;
  final String riesgo;
  final double lat;
  final double lng;
  final int velocidad;
  final double bateria;

  const Vehicle({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.placa,
    required this.tipo,
    this.conductor,
    required this.ruta,
    required this.estado,
    required this.riesgo,
    required this.lat,
    required this.lng,
    required this.velocidad,
    required this.bateria,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) => Vehicle(
        id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
        codigo: json['codigo'] as String? ?? '',
        nombre: json['nombre'] as String? ?? '',
        placa: json['placa'] as String? ?? '',
        tipo: json['tipo'] as String? ?? '',
        conductor: json['conductor_nombre'] as String?,
        ruta: json['ruta'] as String? ?? '',
        estado: json['estado'] as String? ?? 'DETENIDO',
        riesgo: json['riesgo'] as String? ?? 'BAJO',
        lat: jsonNum(json['lat'])?.toDouble() ?? 0,
        lng: jsonNum(json['lng'])?.toDouble() ?? 0,
        velocidad: jsonNum(json['velocidad'])?.toInt() ?? 0,
        bateria: jsonNum(json['bateria'])?.toDouble() ?? 0,
      );

  bool get moving => estado == 'MOVIENDO';
}

class Evento {
  final int id;
  final String tipo;
  final String riesgo;
  final String vehiculo;
  final String conductor;
  final String descripcion;
  final DateTime timestamp;
  final int respuestaMs;

  const Evento({
    required this.id,
    required this.tipo,
    required this.riesgo,
    required this.vehiculo,
    required this.conductor,
    required this.descripcion,
    required this.timestamp,
    required this.respuestaMs,
  });

  factory Evento.fromJson(Map<String, dynamic> json) => Evento(
        id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
        tipo: json['tipo'] as String? ?? 'EVENTO',
        riesgo: json['riesgo'] as String? ?? 'MEDIO',
        vehiculo: json['vehiculo_codigo'] as String? ?? '',
        conductor: json['conductor_nombre'] as String? ?? '',
        descripcion: json['descripcion'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
        respuestaMs: jsonNum(json['respuesta_ms'])?.toInt() ?? 0,
      );
}

class AppConfig {
  final bool alertaSonora;
  final bool alertaVibracion;
  final bool alertaVisual;
  final String numeroEmergencia;
  final int sensibilidad;
  final int umbralAmarillo;
  final int umbralRojo;

  const AppConfig({
    required this.alertaSonora,
    required this.alertaVibracion,
    required this.alertaVisual,
    required this.numeroEmergencia,
    required this.sensibilidad,
    required this.umbralAmarillo,
    required this.umbralRojo,
  });

  factory AppConfig.fromJson(Map<String, dynamic> json) => AppConfig(
        alertaSonora: jsonBool(json['alerta_sonora']),
        alertaVibracion: jsonBool(json['alerta_vibracion']),
        alertaVisual: jsonBool(json['alerta_visual']),
        numeroEmergencia: json['numero_emergencia']?.toString() ?? '123',
        sensibilidad: jsonNum(json['sensibilidad'])?.toInt() ?? 70,
        umbralAmarillo: jsonNum(json['umbral_amarillo'])?.toInt() ?? 50,
        umbralRojo: jsonNum(json['umbral_rojo'])?.toInt() ?? 80,
      );
}
