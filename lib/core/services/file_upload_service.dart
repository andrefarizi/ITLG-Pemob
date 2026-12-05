import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Hasil pemilihan berkas nyata dari penyimpanan perangkat + unggah ke BE.
class UploadedDeviceFile {
  final String name;
  final String localPath;
  final int sizeBytes;
  final String mimeType;
  final String? remoteUrl;
  final bool uploadedToCloud;

  const UploadedDeviceFile({
    required this.name,
    required this.localPath,
    required this.sizeBytes,
    required this.mimeType,
    this.remoteUrl,
    this.uploadedToCloud = false,
  });

  String get extensionLabel {
    final idx = name.lastIndexOf('.');
    if (idx != -1 && idx < name.length - 1) {
      return name.substring(idx + 1).toUpperCase();
    }
    if (mimeType.contains('pdf')) return 'PDF';
    if (mimeType.contains('image')) return 'IMG';
    return 'FILE';
  }

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).round()} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
  }

  String get metaLabel =>
      '$extensionLabel • $formattedSize${uploadedToCloud ? ' • Tersimpan di BE' : ''}';
}

/// Service pemilih berkas/foto nyata dari penyimpanan perangkat (Android SAF)
/// sekaligus pengunggah langsung ke Supabase Storage bucket `itlg-uploads`.
class FileUploadService {
  static final FileUploadService instance = FileUploadService._();
  FileUploadService._();

  static const String bucketName = 'itlg-uploads';
  static const MethodChannel _channel =
      MethodChannel('com.example.itlg_mobile/files');

  final Map<String, String> _localPathByName = {};
  final Map<String, String> _remotePathByName = {};

  String? localPathForName(String name) => _localPathByName[name];
  String? remotePathForName(String name) => _remotePathByName[name];

  /// Membuka pemilih berkas/galeri asli perangkat lalu langsung mengunggahnya
  /// ke Supabase Storage (`itlg-uploads/<folder>/...`).
  /// Mengembalikan `null` jika pengguna membatalkan pemilihan.
  Future<UploadedDeviceFile?> pickAndUpload({
    required String folder,
    bool imagesOnly = false,
  }) async {
    // ── Web / Desktop: gunakan file_picker universal ──────────────────────
    if (kIsWeb || !Platform.isAndroid) {
      return _pickAndUploadViaFilePicker(
          folder: folder, imagesOnly: imagesOnly);
    }

    Map<String, dynamic>? picked;
    try {
      picked = await _channel.invokeMapMethod<String, dynamic>(
        'pickFile',
        {'imagesOnly': imagesOnly},
      );
    } catch (e) {
      debugPrint('[FileUpload] pickFile error: $e');
      return null;
    }

    if (picked == null) return null;

    final name = (picked['name'] as String?) ?? 'berkas';
    final path = (picked['path'] as String?) ?? '';
    final size = (picked['size'] as num?)?.toInt() ?? 0;
    final mimeType =
        (picked['mimeType'] as String?) ?? 'application/octet-stream';

    if (path.isEmpty) return null;

    String? remoteUrl;
    bool uploaded = false;

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        final file = File(path);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
          final objectPath =
              '$folder/${DateTime.now().millisecondsSinceEpoch}_$safeName';

          await client.storage.from(bucketName).uploadBinary(
                objectPath,
                bytes,
                fileOptions: FileOptions(
                  contentType: mimeType,
                  upsert: true,
                ),
              );
          remoteUrl = client.storage.from(bucketName).getPublicUrl(objectPath);
          _remotePathByName[name] = objectPath;
          uploaded = true;
          debugPrint('[FileUpload] Berhasil unggah ke Supabase Storage: $objectPath');
        }
      } catch (e) {
        debugPrint(
            '[FileUpload] Gagal unggah ke bucket $bucketName (tetap pakai berkas perangkat): $e');
      }
    }

    _localPathByName[name] = path;

    return UploadedDeviceFile(
      name: name,
      localPath: path,
      sizeBytes: size,
      mimeType: mimeType,
      remoteUrl: remoteUrl,
      uploadedToCloud: uploaded,
    );
  }

  // ── Web/Desktop: file_picker universal ─────────────────────────────────
  Future<UploadedDeviceFile?> _pickAndUploadViaFilePicker({
    required String folder,
    bool imagesOnly = false,
  }) async {
    final type = imagesOnly ? FileType.image : FileType.custom;
    final allowedExt =
        imagesOnly ? null : ['png', 'jpg', 'jpeg', 'pdf', 'pptx', 'docx'];

    PlatformFile? pf;
    try {
      pf = await FilePicker.pickFile(
        type: allowedExt != null ? FileType.custom : type,
        allowedExtensions: allowedExt,
      );
    } catch (e) {
      debugPrint('[FileUpload] FilePicker error: $e');
      return null;
    }

    if (pf == null) return null;

    // Baca bytes melalui readAsBytes() (API v13)
    final Uint8List bytes;
    try {
      bytes = await pf.readAsBytes();
    } catch (e) {
      debugPrint('[FileUpload] Gagal membaca bytes: $e');
      return null;
    }
    if (bytes.isEmpty) return null;

    final name = pf.name;
    final size = pf.lengthSync() ?? bytes.length;
    final ext = (pf.extension ?? 'bin').toLowerCase();
    final mimeType = _mimeFromExt(ext);

    String? remoteUrl;
    bool uploaded = false;

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
        final objectPath =
            '$folder/${DateTime.now().millisecondsSinceEpoch}_$safeName';
        await client.storage.from(bucketName).uploadBinary(
              objectPath,
              bytes,
              fileOptions: FileOptions(contentType: mimeType, upsert: true),
            );
        remoteUrl = client.storage.from(bucketName).getPublicUrl(objectPath);
        _remotePathByName[name] = objectPath;
        uploaded = true;
        debugPrint('[FileUpload] Web upload sukses: $objectPath');
      } catch (e) {
        debugPrint('[FileUpload] Web upload gagal (file tetap dipilih): $e');
      }
    }

    final localPath = pf.path ?? name;
    _localPathByName[name] = localPath;

    return UploadedDeviceFile(
      name: name,
      localPath: localPath,
      sizeBytes: size,
      mimeType: mimeType,
      remoteUrl: remoteUrl,
      uploadedToCloud: uploaded,
    );
  }

  String _mimeFromExt(String ext) {
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      default:
        return 'application/octet-stream';
    }
  }
}

