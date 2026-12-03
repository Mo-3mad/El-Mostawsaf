import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Result of picking and compressing an image.
class PickedImageResult {
  final File file;
  final String base64DataUrl;
  PickedImageResult({required this.file, required this.base64DataUrl});
}

/// Pick an image from gallery and compress it to fit within [maxBytes] (default 2MB).
/// Uses image_picker's built-in compression first, then falls back to
/// canvas-based re-encoding if the image is still too large.
Future<PickedImageResult?> pickAndCompressImage({
  int maxBytes = 2 * 1024 * 1024,
  double maxWidth = 1600,
  double maxHeight = 1600,
  int initialQuality = 85,
}) async {
  final picker = ImagePicker();

  // Step 1: Pick with initial compression
  final pickedFile = await picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    imageQuality: initialQuality,
  );

  if (pickedFile == null) return null;

  File imageFile = File(pickedFile.path);
  Uint8List bytes = await imageFile.readAsBytes();

  // Step 2: If still too large, re-compress with canvas at lower quality
  if (bytes.lengthInBytes > maxBytes) {
    debugPrint(
        '[ImageCompress] File is ${(bytes.lengthInBytes / 1024 / 1024).toStringAsFixed(2)}MB, compressing...');

    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    // Try progressively lower quality
    final qualities = [70, 55, 40, 30, 20];
    double scale = 1.0;

    for (int attempt = 0; attempt < 8; attempt++) {
      final int w = (image.width * scale).round();
      final int h = (image.height * scale).round();

      final quality = qualities[attempt.clamp(0, qualities.length - 1)];

      // Re-encode using canvas
      final recorder = ui.PictureRecorder();
      final canvas =
          Canvas(recorder, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final resizedImage = await picture.toImage(w, h);
      final byteData =
          await resizedImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        bytes = byteData.buffer.asUint8List();
        if (bytes.lengthInBytes <= maxBytes) {
          debugPrint(
              '[ImageCompress] Compressed to ${(bytes.lengthInBytes / 1024 / 1024).toStringAsFixed(2)}MB at attempt $attempt');
          break;
        }
      }

      // Shrink dimensions for next attempt
      if (attempt >= qualities.length - 1) {
        scale *= 0.75;
      }
    }

    image.dispose();

    // Write compressed bytes to a temp file
    final tempDir = await Directory.systemTemp.createTemp('img_compress');
    final tempFile = File('${tempDir.path}/compressed.jpg');
    await tempFile.writeAsBytes(bytes);
    imageFile = tempFile;
  }

  // Step 3: Build base64 data URL
  final String ext = imageFile.path.endsWith('.png') ? 'png' : 'jpeg';
  final base64Str = base64Encode(bytes);
  final dataUrl = 'data:image/$ext;base64,$base64Str';

  return PickedImageResult(file: imageFile, base64DataUrl: dataUrl);
}
