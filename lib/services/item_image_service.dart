import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PickedItemImage {
  final Uint8List bytes;
  final String ext;
  final String name;

  PickedItemImage({
    required this.bytes,
    required this.ext,
    required this.name,
  });
}

/// Manages local caching, offline queueing, and Supabase Storage sync
/// for product and storage product images.
class ItemImageService {
  static final ItemImageService _instance =
      ItemImageService._internal();
  factory ItemImageService() => _instance;
  ItemImageService._internal();

  static const String bucketName = 'item-images';
  static const String _cacheBoxName = 'item_image_cache_box';
  static const String _pendingBoxName = 'pending_item_images_box';

  Box<Map>? _cacheBox;
  Box<Map>? _pendingBox;
  final ImagePicker _picker = ImagePicker();
  final Set<String> _inFlightDownloads = {};
  String? _imagesDirPath;

  Future<void> init() async {
    _cacheBox ??= await openBoxSafely<Map>(_cacheBoxName);
    _pendingBox ??= await openBoxSafely<Map>(_pendingBoxName);
    if (!kIsWeb && _imagesDirPath == null) {
      final dir = await getApplicationSupportDirectory();
      final imagesDir = Directory('${dir.path}/Stockall/item_images');
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }
      _imagesDirPath = imagesDir.path;
    }
  }

  Future<void> _ensureInitialized() async {
    if (_cacheBox == null ||
        _pendingBox == null ||
        (!kIsWeb && _imagesDirPath == null)) {
      await init();
    }
  }

  String _mimeType(String ext) {
    return switch (ext.toLowerCase()) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'application/octet-stream',
    };
  }

  Future<PickedItemImage?> pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (image == null) return null;
      final bytes = await image.readAsBytes();
      final parts = image.name.split('.');
      final ext =
          parts.length > 1 ? parts.last.toLowerCase() : 'jpg';
      return PickedItemImage(
        bytes: bytes,
        ext: ext,
        name: image.name,
      );
    } catch (e) {
      await mainLocalLog('Error picking item image: $e');
      return null;
    }
  }

  Future<String?> _saveBytesLocally(
    String itemUuid,
    Uint8List bytes,
    String ext,
  ) async {
    await _ensureInitialized();
    if (kIsWeb) {
      await _cacheBox?.put(itemUuid, {
        'base64': base64Encode(bytes),
        'ext': ext,
        'remote_url': _cacheBox?.get(itemUuid)?['remote_url'],
      });
      return null;
    }
    final filePath = '$_imagesDirPath/$itemUuid.$ext';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    final existing = _cacheBox?.get(itemUuid);
    await _cacheBox?.put(itemUuid, {
      'local_path': filePath,
      'ext': ext,
      'remote_url': existing?['remote_url'],
    });
    return filePath;
  }

  Future<void> _deleteLocalCache(String itemUuid) async {
    await _ensureInitialized();
    final entry = _cacheBox?.get(itemUuid);
    if (!kIsWeb && entry != null) {
      final path = entry['local_path'] as String?;
      if (path != null) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    }
    await _cacheBox?.delete(itemUuid);
  }

  bool hasPendingUpload(String itemUuid) {
    final pending = _pendingBox?.get(itemUuid);
    return pending != null && pending['action'] == 'upload';
  }

  bool hasPendingDelete(String itemUuid) {
    final pending = _pendingBox?.get(itemUuid);
    return pending != null && pending['action'] == 'delete';
  }

  /// Returns locally cached image bytes if available and matching [expectedRemoteUrl]
  /// (or if there is a pending offline upload for [itemUuid]).
  Future<Uint8List?> getLocalImageBytes(
    String itemUuid, {
    String? expectedRemoteUrl,
  }) async {
    await _ensureInitialized();
    if (hasPendingDelete(itemUuid)) return null;

    final entry = _cacheBox?.get(itemUuid);
    if (entry == null) return null;

    final isPending = hasPendingUpload(itemUuid);
    final cachedUrl = entry['remote_url'] as String?;
    if (!isPending &&
        expectedRemoteUrl != null &&
        expectedRemoteUrl.isNotEmpty &&
        cachedUrl != expectedRemoteUrl) {
      return null;
    }

    if (kIsWeb) {
      final b64 = entry['base64'] as String?;
      if (b64 == null || b64.isEmpty) return null;
      return base64Decode(b64);
    }

    final localPath = entry['local_path'] as String?;
    if (localPath == null || localPath.isEmpty) return null;
    final file = File(localPath);
    if (await file.exists()) {
      return await file.readAsBytes();
    }
    return null;
  }

  /// Downloads [remoteUrl] in the background and caches it locally for offline use.
  Future<Uint8List?> cacheRemoteImage(
    String itemUuid,
    String remoteUrl,
  ) async {
    if (remoteUrl.isEmpty || _inFlightDownloads.contains(itemUuid)) {
      return null;
    }
    _inFlightDownloads.add(itemUuid);
    try {
      await _ensureInitialized();
      final response = await http.get(Uri.parse(remoteUrl));
      if (response.statusCode == 200 &&
          response.bodyBytes.isNotEmpty) {
        final uriPath = Uri.tryParse(remoteUrl)?.path ?? '';
        final parts = uriPath.split('.');
        final ext =
            parts.length > 1 && parts.last.length <= 5
                ? parts.last.toLowerCase()
                : 'jpg';
        final localPath = await _saveBytesLocally(
          itemUuid,
          response.bodyBytes,
          ext,
        );
        await _cacheBox?.put(itemUuid, {
          if (localPath != null) 'local_path': localPath,
          if (kIsWeb) 'base64': base64Encode(response.bodyBytes),
          'ext': ext,
          'remote_url': remoteUrl,
        });
        return response.bodyBytes;
      }
    } catch (e) {
      await mainLocalLog('Failed to cache item image $itemUuid: $e');
    } finally {
      _inFlightDownloads.remove(itemUuid);
    }
    return null;
  }

  /// Saves the image locally and uploads to Supabase Storage if online,
  /// or queues it for sync if offline. Returns the new public URL if uploaded,
  /// or [previousImageUrl] / null if queued offline.
  Future<String?> saveAndUploadItemImage({
    required String itemUuid,
    required int shopId,
    required bool isStorage,
    required Uint8List bytes,
    required String ext,
    String? previousImageUrl,
  }) async {
    await _ensureInitialized();
    final localPath = await _saveBytesLocally(itemUuid, bytes, ext);
    final isOnline = await ConnectivityProvider().isOnline();

    if (isOnline) {
      try {
        final publicUrl = await _uploadToSupabase(
          itemUuid: itemUuid,
          shopId: shopId,
          isStorage: isStorage,
          bytes: bytes,
          ext: ext,
        );
        await _cacheBox?.put(itemUuid, {
          if (localPath != null) 'local_path': localPath,
          if (kIsWeb) 'base64': base64Encode(bytes),
          'ext': ext,
          'remote_url': publicUrl,
        });
        await _pendingBox?.delete(itemUuid);
        if (previousImageUrl != null &&
            previousImageUrl.isNotEmpty) {
          await deleteFromSupabaseStorage(previousImageUrl);
        }
        return publicUrl;
      } catch (e) {
        await mainLocalLog(
          'Online item image upload failed, queueing offline: $e',
        );
      }
    }

    await _pendingBox?.put(itemUuid, {
      'item_uuid': itemUuid,
      'shop_id': shopId,
      'is_storage': isStorage,
      'action': 'upload',
      'ext': ext,
      if (localPath != null) 'local_path': localPath,
      if (kIsWeb) 'base64': base64Encode(bytes),
      'previous_url': previousImageUrl,
    });
    return previousImageUrl;
  }

  /// Removes an item's local image cache and deletes from Supabase Storage
  /// (or queues deletion if offline).
  Future<void> removeItemImage({
    required String itemUuid,
    required int shopId,
    required bool isStorage,
    String? currentImageUrl,
  }) async {
    await _ensureInitialized();
    await _deleteLocalCache(itemUuid);

    if (currentImageUrl == null || currentImageUrl.isEmpty) {
      await _pendingBox?.delete(itemUuid);
      return;
    }

    final isOnline = await ConnectivityProvider().isOnline();
    if (isOnline) {
      await deleteFromSupabaseStorage(currentImageUrl);
      await _pendingBox?.delete(itemUuid);
    } else {
      await _pendingBox?.put(itemUuid, {
        'item_uuid': itemUuid,
        'shop_id': shopId,
        'is_storage': isStorage,
        'action': 'delete',
        'previous_url': currentImageUrl,
      });
    }
  }

  Future<String> _uploadToSupabase({
    required String itemUuid,
    required int shopId,
    required bool isStorage,
    required Uint8List bytes,
    required String ext,
  }) async {
    final folder = isStorage ? 'storage_products' : 'products';
    final storagePath =
        '$folder/$shopId/$itemUuid-${DateTime.now().millisecondsSinceEpoch}.$ext';
    final supabase = Supabase.instance.client;
    await supabase.storage
        .from(bucketName)
        .uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: _mimeType(ext)),
        );
    return supabase.storage
        .from(bucketName)
        .getPublicUrl(storagePath);
  }

  Future<void> deleteFromSupabaseStorage(String? imageUrl) async {
    if (imageUrl == null || imageUrl.isEmpty) return;
    try {
      final uri = Uri.tryParse(imageUrl);
      if (uri == null) return;
      const marker = '/object/public/$bucketName/';
      final idx = uri.path.indexOf(marker);
      if (idx == -1) return;
      final objectPath = uri.path.substring(idx + marker.length);
      if (objectPath.isNotEmpty) {
        await Supabase.instance.client.storage
            .from(bucketName)
            .remove([objectPath]);
      }
    } catch (e) {
      await mainLocalLog('Failed to delete item image from storage: $e');
    }
  }

  /// Syncs all pending image uploads and deletions for either products
  /// (`isStorage: false`) or storage products (`isStorage: true`).
  Future<void> syncPendingImages({
    required bool isStorage,
    required Future<void> Function(
      String itemUuid,
      String? newImageUrl,
    )
    onImageUrlSynced,
  }) async {
    await _ensureInitialized();
    final isOnline = await ConnectivityProvider().isOnline();
    if (!isOnline || _pendingBox == null || _pendingBox!.isEmpty) {
      return;
    }

    final keys = _pendingBox!.keys.toList();
    for (final key in keys) {
      final raw = _pendingBox!.get(key);
      if (raw == null) continue;
      final entry = Map<String, dynamic>.from(raw);
      if ((entry['is_storage'] as bool? ?? false) != isStorage) {
        continue;
      }

      final itemUuid = entry['item_uuid'] as String?;
      final shopId = entry['shop_id'] as int?;
      final action = entry['action'] as String?;
      if (itemUuid == null || shopId == null || action == null) {
        await _pendingBox!.delete(key);
        continue;
      }

      try {
        if (action == 'upload') {
          Uint8List? bytes;
          final ext = (entry['ext'] as String?) ?? 'jpg';
          if (kIsWeb) {
            final b64 = entry['base64'] as String?;
            if (b64 != null && b64.isNotEmpty) {
              bytes = base64Decode(b64);
            }
          } else {
            final path = entry['local_path'] as String?;
            if (path != null && path.isNotEmpty) {
              final file = File(path);
              if (await file.exists()) {
                bytes = await file.readAsBytes();
              }
            }
          }
          if (bytes == null) {
            await _pendingBox!.delete(key);
            continue;
          }

          final publicUrl = await _uploadToSupabase(
            itemUuid: itemUuid,
            shopId: shopId,
            isStorage: isStorage,
            bytes: bytes,
            ext: ext,
          );
          final prevUrl = entry['previous_url'] as String?;
          if (prevUrl != null && prevUrl.isNotEmpty) {
            await deleteFromSupabaseStorage(prevUrl);
          }

          await _cacheBox?.put(itemUuid, {
            if (!kIsWeb && entry['local_path'] != null)
              'local_path': entry['local_path'],
            if (kIsWeb && entry['base64'] != null)
              'base64': entry['base64'],
            'ext': ext,
            'remote_url': publicUrl,
          });

          await onImageUrlSynced(itemUuid, publicUrl);
          await _pendingBox!.delete(key);
        } else if (action == 'delete') {
          final prevUrl = entry['previous_url'] as String?;
          await deleteFromSupabaseStorage(prevUrl);
          await onImageUrlSynced(itemUuid, null);
          await _pendingBox!.delete(key);
        }
      } catch (e) {
        await mainLocalLog(
          'Pending item image sync failed for $itemUuid: $e',
        );
      }
    }
  }
}
