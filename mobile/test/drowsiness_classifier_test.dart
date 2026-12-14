import 'package:flutter_test/flutter_test.dart';
import 'package:smartroad_sos/services/drowsiness_classifier.dart';

void main() {
  test('sustained eye closure reaches critical sooner at higher sensitivity',
      () {
    final risk = DrowsinessClassifier.classify(
      perclos: 100,
      eyesClosed: const Duration(milliseconds: 900),
      sampleCount: 4,
      sampleWindow: const Duration(seconds: 1),
      sensitivity: 100,
    );

    expect(risk, 'CRITICO');
  });

  test('a single closed-eye frame does not trigger a critical alarm', () {
    final risk = DrowsinessClassifier.classify(
      perclos: 100,
      eyesClosed: Duration.zero,
      sampleCount: 1,
      sampleWindow: Duration.zero,
      sensitivity: 100,
    );

    expect(risk, 'BAJO');
  });

  test('moderate perclos becomes a warning after enough samples', () {
    final risk = DrowsinessClassifier.classify(
      perclos: 40,
      eyesClosed: Duration.zero,
      sampleCount: 6,
      sampleWindow: const Duration(seconds: 2),
      sensitivity: 70,
    );

    expect(risk, 'MEDIO');
  });
}
