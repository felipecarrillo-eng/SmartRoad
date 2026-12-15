import 'package:flutter_test/flutter_test.dart';
import 'package:smartroad_sos/models.dart';

void main() {
  test('driver profile accepts numeric values serialized as strings', () {
    final profile = DriverProfile.fromJson({
      'modelo_vehiculo': '2024',
      'fatiga_actual': '18.5',
      'jornada_horas': '7.25',
      'kilometros': '42',
    });

    expect(profile.modeloVehiculo, 2024);
    expect(profile.fatigaActual, 18.5);
    expect(profile.jornadaHoras, 7.25);
    expect(profile.kilometros, 42);
  });

  test('app config parses string numbers and boolean flags', () {
    final config = AppConfig.fromJson({
      'alerta_sonora': '1',
      'alerta_vibracion': 'true',
      'alerta_visual': '0',
      'sensibilidad': '80',
      'umbral_amarillo': '45',
      'umbral_rojo': '75',
    });

    expect(config.alertaSonora, isTrue);
    expect(config.alertaVibracion, isTrue);
    expect(config.alertaVisual, isFalse);
    expect(config.sensibilidad, 80);
    expect(config.umbralAmarillo, 45);
    expect(config.umbralRojo, 75);
  });
}
