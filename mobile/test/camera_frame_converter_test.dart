import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartroad_sos/services/camera_frame_converter.dart';

void main() {
  test('trims trailing padding from an NV21 camera frame', () {
    final result = compactNv21Bytes(
      bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6, 99, 99]),
      width: 2,
      height: 2,
    );

    expect(result, [1, 2, 3, 4, 5, 6]);
  });

  test('rejects NV21 data shorter than the image dimensions require', () {
    final result = compactNv21Bytes(
      bytes: Uint8List.fromList([1, 2, 3]),
      width: 2,
      height: 2,
    );

    expect(result, isNull);
  });

  test('converts planar YUV 4:2:0 to NV21 VU order', () {
    final result = yuv420ToNv21(
      width: 2,
      height: 2,
      planes: [
        Uint8List.fromList([1, 2, 3, 4]),
        Uint8List.fromList([5]),
        Uint8List.fromList([6]),
      ],
      bytesPerRow: [2, 1, 1],
      bytesPerPixel: [1, 1, 1],
    );

    expect(result, [1, 2, 3, 4, 6, 5]);
  });

  test('respects padded rows and chroma pixel strides', () {
    final result = yuv420ToNv21(
      width: 4,
      height: 2,
      planes: [
        Uint8List.fromList([1, 2, 3, 4, 99, 5, 6, 7, 8]),
        Uint8List.fromList([9, 99, 10]),
        Uint8List.fromList([11, 99, 12]),
      ],
      bytesPerRow: [5, 4, 4],
      bytesPerPixel: [1, 2, 2],
    );

    expect(result, [1, 2, 3, 4, 5, 6, 7, 8, 11, 9, 12, 10]);
  });

  test('rejects invalid plane layouts rather than passing corrupt frames', () {
    final result = yuv420ToNv21(
      width: 2,
      height: 2,
      planes: [Uint8List(4)],
      bytesPerRow: [2],
      bytesPerPixel: [1],
    );

    expect(result, isNull);
  });
}
