import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_exception.dart';

enum ProfilePhotoSource { gallery, camera }

enum PhotoUploadStage { idle, compressing, uploading, done, error }

final class CompressedPhotoData {
  const CompressedPhotoData({
    required this.bytes,
    this.contentType = 'image/webp',
  });

  final Uint8List bytes;
  final String contentType;

  int get size => bytes.length;
}

final class UploadedPlayerPhoto {
  const UploadedPlayerPhoto({
    required this.objectKey,
    required this.publicUrl,
  });

  final String objectKey;
  final String publicUrl;
}

abstract interface class ProfilePhotoPicker {
  Future<CompressedPhotoData?> pickAndCompress(ProfilePhotoSource source);
}

/// Picks an image from gallery or camera and compresses it to `image/webp`
/// (`<= 2 MB`, max dimension `1200 px`, `q=80`, with one `q=65` fallback).
final class DeviceProfilePhotoPicker implements ProfilePhotoPicker {
  DeviceProfilePhotoPicker({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  static const int maxDimension = 1200;
  static const int defaultQuality = 80;
  static const int fallbackQuality = 65;
  static const int maxOutputBytes = 2 * 1024 * 1024; // 2 MB

  final ImagePicker _picker;

  /// Validates the RIFF/WEBP magic header (`RIFF....WEBP`).
  static bool isValidWebpBytes(Uint8List bytes) {
    if (bytes.length < 12) return false;
    return bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50; // P
  }

  @override
  Future<CompressedPhotoData?> pickAndCompress(
    ProfilePhotoSource source,
  ) async {
    try {
      final imageSource = source == ProfilePhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery;
      final picked = await _picker.pickImage(
        source: imageSource,
        maxWidth: maxDimension.toDouble(),
        maxHeight: maxDimension.toDouble(),
      );
      if (picked == null) {
        return null;
      }

      final rawBytes = await picked.readAsBytes();
      if (rawBytes.isEmpty) {
        throw const ApiException(
          kind: ApiErrorKind.validation,
          message: 'El archivo seleccionado está vacío.',
        );
      }

      var compressed = await FlutterImageCompress.compressWithList(
        rawBytes,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: defaultQuality,
        format: CompressFormat.webp,
        keepExif: false,
      );

      if (compressed.length > maxOutputBytes) {
        compressed = await FlutterImageCompress.compressWithList(
          rawBytes,
          minWidth: maxDimension,
          minHeight: maxDimension,
          quality: fallbackQuality,
          format: CompressFormat.webp,
          keepExif: false,
        );
      }

      if (compressed.isEmpty) {
        throw const ApiException(
          kind: ApiErrorKind.unknown,
          message: 'No se pudo comprimir la imagen seleccionada.',
        );
      }

      if (compressed.length > maxOutputBytes) {
        throw const ApiException(
          kind: ApiErrorKind.validation,
          message:
              'La imagen comprimida supera el límite de 2 MB. Elige una foto más liviana.',
        );
      }

      if (!isValidWebpBytes(compressed)) {
        throw const ApiException(
          kind: ApiErrorKind.validation,
          message: 'No se pudo generar un archivo WebP válido.',
        );
      }

      return CompressedPhotoData(bytes: compressed);
    } on ApiException {
      rethrow;
    } on MissingPluginException {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'La selección o compresión de imágenes no está disponible en este dispositivo.',
      );
    } on PlatformException catch (e) {
      final isDenied = e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('access');
      throw ApiException(
        kind: isDenied ? ApiErrorKind.forbidden : ApiErrorKind.unknown,
        message: isDenied
            ? 'No se concedió permiso para acceder a la cámara o galería.'
            : 'No se pudo procesar la imagen seleccionada.',
      );
    } catch (_) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'No se pudo procesar la imagen seleccionada.',
      );
    }
  }
}
