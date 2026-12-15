import 'dart:typed_data';

Uint8List? compactNv21Bytes({
  required Uint8List bytes,
  required int width,
  required int height,
}) {
  if (width <= 0 || height <= 0 || width.isOdd || height.isOdd) {
    return null;
  }

  final requiredLength = width * height * 3 ~/ 2;
  if (bytes.length < requiredLength) return null;
  return Uint8List.fromList(bytes.sublist(0, requiredLength));
}

Uint8List? yuv420ToNv21({
  required int width,
  required int height,
  required List<Uint8List> planes,
  required List<int> bytesPerRow,
  required List<int> bytesPerPixel,
}) {
  if (width <= 0 ||
      height <= 0 ||
      width.isOdd ||
      height.isOdd ||
      planes.length != 3 ||
      bytesPerRow.length != 3 ||
      bytesPerPixel.length != 3 ||
      bytesPerRow.any((stride) => stride <= 0) ||
      bytesPerPixel.any((stride) => stride <= 0)) {
    return null;
  }

  final ySize = width * height;
  final output = Uint8List(ySize + ySize ~/ 2);
  var outputIndex = 0;

  for (var row = 0; row < height; row++) {
    for (var column = 0; column < width; column++) {
      final inputIndex = row * bytesPerRow[0] + column * bytesPerPixel[0];
      if (inputIndex >= planes[0].length) return null;
      output[outputIndex++] = planes[0][inputIndex];
    }
  }

  for (var row = 0; row < height ~/ 2; row++) {
    for (var column = 0; column < width ~/ 2; column++) {
      final vIndex = row * bytesPerRow[2] + column * bytesPerPixel[2];
      final uIndex = row * bytesPerRow[1] + column * bytesPerPixel[1];
      if (vIndex >= planes[2].length || uIndex >= planes[1].length) {
        return null;
      }
      output[outputIndex++] = planes[2][vIndex];
      output[outputIndex++] = planes[1][uIndex];
    }
  }

  return output;
}
