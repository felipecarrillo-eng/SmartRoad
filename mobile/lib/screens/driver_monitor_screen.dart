import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../models.dart';
import '../services/api.dart';
import '../services/camera_frame_converter.dart';
import '../services/drowsiness_classifier.dart';
import '../theme.dart';

class DriverMonitorScreen extends StatefulWidget {
  const DriverMonitorScreen({super.key, required this.user});

  final User user;

  @override
  State<DriverMonitorScreen> createState() => _DriverMonitorScreenState();
}

class _DriverMonitorScreenState extends State<DriverMonitorScreen>
    with WidgetsBindingObserver {
  static const MethodChannel _alarmChannel = MethodChannel('smartroad/alarm');

  final ApiClient _api = ApiClient();
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.15,
    ),
  );
  final List<_EyeSample> _samples = [];
  CameraController? _camera;
  Timer? _alarmTimer;
  DateTime? _closedSince;
  DateTime? _normalSince;
  bool _processingFrame = false;
  bool _cameraStarting = false;
  bool _disposing = false;
  bool _loading = true;
  bool _alarmActive = false;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;
  bool _hasFace = false;
  int _perclos = 0;
  int _sensitivity = 70;
  String _reportedLevel = 'BAJO';
  String? _error;
  String? _networkError;
  String? _alarmError;
  Completer<void>? _frameCompletion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadConfig();
    _startCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposing) return;
    final camera = _camera;
    if (camera == null) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_stopImageStream(camera));
      _alarmTimer?.cancel();
      unawaited(_syncNativeAlarm(forceStop: true));
    } else if (state == AppLifecycleState.resumed &&
        camera.value.isInitialized) {
      _startImageStream(camera);
      if (_alarmActive) _updateAlarmOutput();
    }
  }

  Future<void> _stopImageStream(CameraController camera) async {
    try {
      if (camera.value.isInitialized && camera.value.isStreamingImages) {
        await camera.stopImageStream();
      }
    } catch (error, stackTrace) {
      debugPrint('No se pudo detener el flujo de cámara: $error\n$stackTrace');
    }
  }

  Future<void> _loadConfig() async {
    try {
      final raw = await _api.config();
      if (!mounted) return;
      final config = AppConfig.fromJson(raw);
      setState(() {
        _soundEnabled = config.alertaSonora;
        _vibrationEnabled = config.alertaVibracion;
        _sensitivity = config.sensibilidad.clamp(20, 100).toInt();
      });
      if (_alarmActive) _updateAlarmOutput();
    } catch (error) {
      if (mounted) {
        setState(() => _networkError =
            'No se pudo cargar la configuración de alarmas: $error');
      }
    }
  }

  Future<void> _startCamera() async {
    if (!mounted || _disposing || _cameraStarting) return;
    _cameraStarting = true;
    if (_alarmActive) _setAlarm(false);
    _samples.clear();
    _closedSince = null;
    _normalSince = null;
    _reportedLevel = 'BAJO';
    setState(() {
      _loading = true;
      _error = null;
      _hasFace = false;
      _perclos = 0;
    });
    CameraController? controller;
    try {
      final previousCamera = _camera;
      _camera = null;
      await _releaseCamera(previousCamera);
      if (!mounted || _disposing) return;
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('El dispositivo no tiene una cámara disponible.');
      }
      final cameraDescription = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        cameraDescription,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (!mounted || _disposing) {
        await controller.dispose();
        return;
      }
      _camera = controller;
      setState(() => _loading = false);
      await _startImageStream(controller);
    } catch (error) {
      if (controller != null) {
        try {
          await _releaseCamera(controller);
        } catch (disposeError, stackTrace) {
          debugPrint(
            'No se pudo liberar la cámara después del error: '
            '$disposeError\n$stackTrace',
          );
        }
      }
      if (identical(_camera, controller)) _camera = null;
      _markMonitoringUnavailable('No se pudo iniciar la cámara: $error');
    } finally {
      _cameraStarting = false;
    }
  }

  Future<void> _startImageStream(CameraController camera) async {
    if (!mounted || _disposing || !camera.value.isInitialized) return;
    if (!camera.value.isStreamingImages) {
      await camera.startImageStream(_processCameraImage);
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (!mounted || _disposing || _processingFrame || _error != null) return;
    if (image.planes.isEmpty) {
      debugPrint('Se descartó un frame de cámara sin planos.');
      return;
    }
    final camera = _camera;
    if (camera == null ||
        !camera.value.isInitialized ||
        !camera.value.isStreamingImages) {
      return;
    }

    _processingFrame = true;
    final completion = Completer<void>();
    _frameCompletion = completion;
    _PreparedCameraInput? preparedInput;
    try {
      final rotation = _imageRotation(camera);
      if (rotation == null) {
        _markMonitoringUnavailable(
          'No se pudo determinar una rotación válida para la cámara.',
        );
        return;
      }
      preparedInput = _inputImageFromCameraImage(image, rotation);
      if (preparedInput == null) {
        _markMonitoringUnavailable(
          'El formato o tamaño del frame no es válido para ML Kit.\n'
          '${_cameraFrameInfo(image)}',
        );
        return;
      }
      final faces = await _detector.processImage(preparedInput.image);
      if (!mounted || _disposing || !identical(_camera, camera)) return;
      _processFaces(faces);
    } catch (error) {
      final frameInfo = _cameraFrameInfo(image, preparedInput);
      debugPrint('Falló el análisis de la cámara: $error; $frameInfo');
      final message = error is PlatformException
          ? '${error.code}: ${error.message ?? error.details ?? ''}'
          : error.toString();
      final summary = message.split('\n').first.trim();
      final shortMessage =
          summary.length > 140 ? '${summary.substring(0, 140)}…' : summary;
      _markMonitoringUnavailable(
        'Falló el análisis: $shortMessage\n$frameInfo',
      );
    } finally {
      _processingFrame = false;
      if (identical(_frameCompletion, completion)) _frameCompletion = null;
      if (!completion.isCompleted) completion.complete();
    }
  }

  String _cameraFrameInfo(
    CameraImage image, [
    _PreparedCameraInput? preparedInput,
  ]) {
    final planes = image.planes
        .map((plane) =>
            '${plane.bytes.length}B/${plane.bytesPerRow}/${plane.bytesPerPixel ?? 1}')
        .join(', ');
    final inputInfo = preparedInput == null
        ? 'entrada ML Kit: no preparada'
        : 'entrada ML Kit: ${preparedInput.bytesLength}B, '
            '${preparedInput.format.rawValue}, '
            'stride ${preparedInput.bytesPerRow}, '
            'rotación ${preparedInput.rotation.rawValue}';
    return 'Captura ${image.format.group}/${image.format.raw}, '
        '${image.width}x${image.height}, planos: $planes; $inputInfo';
  }

  void _markMonitoringUnavailable(String message) {
    final shouldStopAlarm = _alarmActive;
    _alarmTimer?.cancel();
    _samples.clear();
    _closedSince = null;
    _normalSince = null;
    _reportedLevel = 'BAJO';
    if (mounted && !_disposing) {
      setState(() {
        _loading = false;
        _error = message;
        _alarmActive = false;
        _hasFace = false;
        _perclos = 0;
      });
    } else {
      _alarmActive = false;
    }
    if (shouldStopAlarm) {
      unawaited(_syncNativeAlarm(forceStop: true));
    }
  }

  InputImageRotation? _imageRotation(CameraController camera) {
    const orientations = {
      DeviceOrientation.portraitUp: 0,
      DeviceOrientation.landscapeLeft: 90,
      DeviceOrientation.portraitDown: 180,
      DeviceOrientation.landscapeRight: 270,
    };
    final deviceRotation = orientations[camera.value.deviceOrientation];
    if (deviceRotation == null) return null;
    final sensorOrientation = camera.description.sensorOrientation;
    final rotation =
        camera.description.lensDirection == CameraLensDirection.front
            ? (sensorOrientation + deviceRotation) % 360
            : (sensorOrientation - deviceRotation + 360) % 360;
    return InputImageRotationValue.fromRawValue(rotation);
  }

  _PreparedCameraInput? _inputImageFromCameraImage(
    CameraImage image,
    InputImageRotation rotation,
  ) {
    if (image.width <= 0 || image.height <= 0 || image.planes.isEmpty) {
      return null;
    }

    Uint8List? bytes;
    var format = InputImageFormat.nv21;
    late final int bytesPerRow;

    if (Platform.isAndroid) {
      if (image.format.group == ImageFormatGroup.yuv420 &&
          image.format.raw == InputImageFormat.yuv_420_888.rawValue &&
          image.planes.length == 3) {
        bytes = yuv420ToNv21(
          width: image.width,
          height: image.height,
          planes: image.planes.map((plane) => plane.bytes).toList(),
          bytesPerRow: image.planes.map((plane) => plane.bytesPerRow).toList(),
          bytesPerPixel:
              image.planes.map((plane) => plane.bytesPerPixel ?? 1).toList(),
        );
      } else {
        return null;
      }
      bytesPerRow = image.width;
      final expectedLength = image.width * image.height * 3 ~/ 2;
      if (image.width.isOdd ||
          image.height.isOdd ||
          bytes == null ||
          bytes.length != expectedLength) {
        return null;
      }
    } else if (Platform.isIOS &&
        image.format.group == ImageFormatGroup.bgra8888 &&
        image.format.raw == InputImageFormat.bgra8888.rawValue &&
        image.planes.length == 1) {
      bytes = image.planes.first.bytes;
      format = InputImageFormat.bgra8888;
      bytesPerRow = image.planes.first.bytesPerRow;
      if (bytesPerRow < image.width * 4 ||
          bytes.length < bytesPerRow * image.height) {
        return null;
      }
    } else {
      return null;
    }

    return _PreparedCameraInput(
      image: InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: bytesPerRow,
        ),
      ),
      bytesLength: bytes.length,
      bytesPerRow: bytesPerRow,
      format: format,
      rotation: rotation,
    );
  }

  void _processFaces(List<Face> faces) {
    final now = DateTime.now();
    if (faces.isEmpty) {
      _closedSince = null;
      setState(() => _hasFace = false);
      return;
    }
    final face = faces.first;
    final left = face.leftEyeOpenProbability;
    final right = face.rightEyeOpenProbability;
    if (left == null || right == null) {
      _closedSince = null;
      setState(() => _hasFace = true);
      return;
    }
    final closed = left < 0.25 && right < 0.25;
    _samples.add(_EyeSample(now, closed));
    _samples.removeWhere(
        (sample) => now.difference(sample.time) > const Duration(seconds: 10));
    if (closed) {
      _closedSince ??= now;
      _normalSince = null;
    } else {
      _closedSince = null;
      _normalSince ??= now;
    }
    final closedCount = _samples.where((sample) => sample.closed).length;
    final perclos =
        (_samples.isEmpty ? 0 : closedCount * 100 / _samples.length).round();
    setState(() {
      _hasFace = true;
      _perclos = perclos;
    });

    final sampleWindow = _samples.length < 2
        ? Duration.zero
        : now.difference(_samples.first.time);
    final eyesClosed =
        _closedSince == null ? Duration.zero : now.difference(_closedSince!);
    final nextLevel = DrowsinessClassifier.classify(
      perclos: perclos,
      eyesClosed: eyesClosed,
      sampleCount: _samples.length,
      sampleWindow: sampleWindow,
      sensitivity: _sensitivity,
    );
    if (_alarmActive &&
        nextLevel != 'CRITICO' &&
        _normalSince != null &&
        now.difference(_normalSince!) < const Duration(seconds: 3)) {
      return;
    }
    if (nextLevel == 'BAJO' && _reportedLevel != 'BAJO') {
      if (_normalSince != null &&
          now.difference(_normalSince!) < const Duration(seconds: 5)) {
        return;
      }
    }
    if (nextLevel != _reportedLevel) {
      _reportedLevel = nextLevel;
      _sendLevel(nextLevel);
    }
    _setAlarm(nextLevel == 'CRITICO');
  }

  Future<void> _sendLevel(String level) async {
    try {
      await _api.testDriverDrowsiness(
        nivel: level,
        descripcion: level == 'BAJO'
            ? 'El análisis de cámara detectó recuperación del conductor.'
            : 'Somnolencia detectada por análisis facial local desde la cámara del celular.',
      );
      if (mounted) setState(() => _networkError = null);
    } catch (error) {
      if (mounted) {
        setState(() => _networkError =
            'Evento detectado, pero no se pudo sincronizar: $error');
      }
    }
  }

  void _setAlarm(bool active) {
    if (_alarmActive == active) return;
    setState(() => _alarmActive = active);
    _updateAlarmOutput();
  }

  void _updateAlarmOutput() {
    _alarmTimer?.cancel();
    if (_alarmActive &&
        (_vibrationEnabled || (_soundEnabled && !Platform.isAndroid))) {
      _alarmTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_soundEnabled && !Platform.isAndroid) {
          SystemSound.play(SystemSoundType.alert);
        }
        if (_vibrationEnabled) HapticFeedback.heavyImpact();
      });
      if (_vibrationEnabled) HapticFeedback.heavyImpact();
    }
    unawaited(_syncNativeAlarm());
  }

  Future<void> _syncNativeAlarm({bool forceStop = false}) async {
    if (!Platform.isAndroid) return;
    final method =
        !forceStop && _alarmActive && _soundEnabled ? 'start' : 'stop';
    try {
      await _alarmChannel.invokeMethod<void>(method);
      if (mounted && _alarmError != null) {
        setState(() => _alarmError = null);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _alarmError = 'No se pudo reproducir la alarma: $error');
      }
    }
  }

  @override
  void dispose() {
    _disposing = true;
    WidgetsBinding.instance.removeObserver(this);
    _alarmTimer?.cancel();
    unawaited(_syncNativeAlarm(forceStop: true));
    final camera = _camera;
    _camera = null;
    unawaited(_disposeCameraAndDetector(camera));
    super.dispose();
  }

  Future<void> _releaseCamera(CameraController? camera) async {
    if (camera == null) {
      final processing = _frameCompletion?.future;
      if (processing != null) await processing;
      return;
    }

    try {
      if (camera.value.isInitialized && camera.value.isStreamingImages) {
        await camera.stopImageStream();
      }
    } finally {
      final processing = _frameCompletion?.future;
      if (processing != null) await processing;
      await camera.dispose();
    }
  }

  Future<void> _disposeCameraAndDetector(CameraController? camera) async {
    try {
      await _releaseCamera(camera);
    } catch (error, stackTrace) {
      debugPrint('No se pudo liberar la cámara: $error\n$stackTrace');
    }

    try {
      final processing = _frameCompletion?.future;
      if (processing != null) await processing;
      await _detector.close();
    } catch (error, stackTrace) {
      debugPrint('No se pudo cerrar el detector facial: $error\n$stackTrace');
    }
  }

  @override
  Widget build(BuildContext context) {
    final monitoringUnavailable = _error != null;
    final risk = _alarmActive || _perclos >= 65
        ? 'CRITICO'
        : _perclos >= 30
            ? 'MEDIO'
            : 'BAJO';
    final color = monitoringUnavailable ? AppColors.muted : riskColor(risk);
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                const Icon(Icons.shield_rounded,
                    color: AppColors.danger, size: 28),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Monitoreo del conductor',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 16)),
                        Text(widget.user.nombre,
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 11)),
                      ]),
                ),
                Text(
                    monitoringUnavailable
                        ? 'NO DISPONIBLE'
                        : _loading
                            ? 'INICIANDO'
                            : 'EN VIVO',
                    style: TextStyle(
                        color: monitoringUnavailable
                            ? AppColors.dangerBright
                            : AppColors.success,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: _loading
                        ? const ColoredBox(
                            color: AppColors.surface,
                            child: Center(
                                child: CircularProgressIndicator(
                                    color: AppColors.danger)))
                        : _error != null
                            ? _CameraError(
                                message: _error!, onRetry: _startCamera)
                            : _camera == null
                                ? const ColoredBox(
                                    color: AppColors.surface,
                                    child: Center(
                                        child: Text('Cámara no disponible')))
                                : CameraPreview(_camera!),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  color: _alarmActive
                      ? AppColors.danger.withValues(alpha: 0.16)
                      : AppColors.surface,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(
                                monitoringUnavailable
                                    ? Icons.error_outline_rounded
                                    : _alarmActive
                                        ? Icons.warning_rounded
                                        : Icons.remove_red_eye,
                                color: color),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(
                                    monitoringUnavailable
                                        ? 'Monitoreo no disponible'
                                        : _alarmActive
                                            ? 'PELIGRO · Alarma activa'
                                            : 'Riesgo $risk',
                                    style: TextStyle(
                                        color: color,
                                        fontWeight: FontWeight.w900))),
                            if (!monitoringUnavailable)
                              Text('$_perclos%',
                                  style: TextStyle(
                                      color: color,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900)),
                          ]),
                          const SizedBox(height: 8),
                          Text(
                            monitoringUnavailable
                                ? 'El análisis de cámara se detuvo. Reintenta para continuar.'
                                : _hasFace
                                    ? 'Análisis de ojos activo · PERCLOS de los últimos 10 segundos'
                                    : 'Alinea tu rostro con la cámara para iniciar el análisis',
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 12),
                          ),
                          if (!monitoringUnavailable) ...[
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                                value: _perclos / 100,
                                color: color,
                                backgroundColor: AppColors.surface3),
                          ],
                        ]),
                  ),
                ),
                if (_networkError != null) ...[
                  const SizedBox(height: 8),
                  Text(_networkError!,
                      style: const TextStyle(
                          color: AppColors.dangerBright, fontSize: 11)),
                ],
                if (_alarmError != null) ...[
                  const SizedBox(height: 8),
                  Text(_alarmError!,
                      style: const TextStyle(
                          color: AppColors.dangerBright, fontSize: 11)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreparedCameraInput {
  const _PreparedCameraInput({
    required this.image,
    required this.bytesLength,
    required this.bytesPerRow,
    required this.format,
    required this.rotation,
  });

  final InputImage image;
  final int bytesLength;
  final int bytesPerRow;
  final InputImageFormat format;
  final InputImageRotation rotation;
}

class _EyeSample {
  const _EyeSample(this.time, this.closed);

  final DateTime time;
  final bool closed;
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              OutlinedButton(
                  onPressed: onRetry, child: const Text('Reintentar')),
            ]),
          ),
        ),
      );
}
