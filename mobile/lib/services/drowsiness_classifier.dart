class DrowsinessClassifier {
  const DrowsinessClassifier._();

  static Duration closureThreshold(int sensitivity) {
    final normalized = sensitivity.clamp(20, 100);
    final milliseconds = 1800 - ((normalized - 20) * 12.5).round();
    return Duration(milliseconds: milliseconds);
  }

  static String classify({
    required int perclos,
    required Duration eyesClosed,
    required int sampleCount,
    required Duration sampleWindow,
    required int sensitivity,
  }) {
    final threshold = closureThreshold(sensitivity);
    final sustainedClosure = eyesClosed >= threshold;
    final sustainedHighPerclos = sampleCount >= 3 &&
        sampleWindow >= threshold &&
        perclos >= 90;

    if (sustainedClosure || sustainedHighPerclos) return 'CRITICO';
    if (sampleCount >= 6 && perclos >= 30) return 'MEDIO';
    return 'BAJO';
  }
}
