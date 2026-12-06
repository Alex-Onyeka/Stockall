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

class ItemImageDraft {
  final String id;
  final String? existingUrl;
  final PickedItemImage? pickedImage;
  final bool isPrimary;

  const ItemImageDraft({
    required this.id,
    this.existingUrl,
    this.pickedImage,
    this.isPrimary = false,
  });

  ItemImageDraft copyWith({
    String? existingUrl,
    PickedItemImage? pickedImage,
    bool? isPrimary,
  }) {
    return ItemImageDraft(
      id: id,
      existingUrl: existingUrl ?? this.existingUrl,
      pickedImage: pickedImage ?? this.pickedImage,
      isPrimary: isPrimary ?? this.isPrimary,
    );
  }
}

class ItemImagesSaveResult {
  final String? primaryImageUrl;
  final List<String> imageUrls;

  const ItemImagesSaveResult({
    required this.primaryImageUrl,
    required this.imageUrls,
  });
}

/// Manages local caching, offline queueing, and Supabase Storage sync/cleanup
/// for product and storage product images (supporting multiple images per item).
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
  bool _hiveReady = false;
  final ImagePicker _picker = ImagePicker();
  final Set<String> _inFlightDownloads = {};
  String? _imagesDirPath;

  bool get hasPendingImages =>
      _pendingBox != null && _pendingBox!.isOpen && _pendingBox!.isNotEmpty;

  Future<void> init({bool withHive = false}) async {
    if (!kIsWeb && _imagesDirPath == null) {
      try {
        final dir = await getApplicationSupportDirectory();
        final imagesDir = Directory('${dir.path}/Stockall/item_images');
        if (!await imagesDir.exists()) {
          await imagesDir.create(recursive: true);
        }
        _imagesDirPath = imagesDir.path;
      } catch (_) {}
    }
    if (withHive) {
      _hiveReady = true;
    }
    if (_hiveReady) {
      _cacheBox ??= await openBoxSafely<Map>(_cacheBoxName);
      _pendingBox ??= await openBoxSafely<Map>(_pendingBoxName);
    }
  }

  Future<void> _ensureInitialized() async {
    if ((_hiveReady && (_cacheBox == null || _pendingBox == null)) ||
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

  /// Deterministic, cross-isolate-safe cache key for a remote URL.
  String _urlCacheKey(String url) {
    var h1 = 5381;
    var h2 = 0x811c9dc5;
    for (var i = 0; i < url.length; i++) {
      final c = url.codeUnitAt(i);
      h1 = ((h1 << 5) + h1 + c) & 0xffffffff;
      h2 = (h2 ^ c) & 0xffffffff;
      h2 = ((h2 << 5) - h2 + c) & 0xffffffff;
    }
    return 'url_${h1.toRadixString(16)}_${h2.toRadixString(16)}';
  }

  String _extFromUrl(String url) {
    final uriPath = Uri.tryParse(url)?.path ?? '';
    final parts = uriPath.split('.');
    if (parts.length > 1 && parts.last.length <= 5) {
      return parts.last.toLowerCase();
    }
    return 'jpg';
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

  Future<List<PickedItemImage>> pickMultipleImages({
    required int maxRemaining,
  }) async {
    if (maxRemaining <= 0) return [];
    if (maxRemaining == 1) {
      final single = await pickImage();
      return single != null ? [single] : [];
    }
    try {
      final images = await _picker.pickMultiImage(
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (images.isEmpty) return [];
      final picked = <PickedItemImage>[];
      for (final image in images.take(maxRemaining)) {
        final bytes = await image.readAsBytes();
        final parts = image.name.split('.');
        final ext =
            parts.length > 1 ? parts.last.toLowerCase() : 'jpg';
        picked.add(
          PickedItemImage(
            bytes: bytes,
            ext: ext,
            name: image.name,
          ),
        );
      }
      return picked;
    } catch (e) {
      await mainLocalLog('Error picking multiple item images: $e');
      return [];
    }
  }

  Future<String?> _saveBytesLocally(
    String cacheKey,
    Uint8List bytes,
    String ext, {
    String? remoteUrl,
  }) async {
    await _ensureInitialized();
    if (kIsWeb) {
      await _cacheBox?.put(cacheKey, {
        'base64': base64Encode(bytes),
        'ext': ext,
        if (remoteUrl != null) 'remote_url': remoteUrl,
      });
      return null;
    }
    final filePath = '$_imagesDirPath/$cacheKey.$ext';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    await _cacheBox?.put(cacheKey, {
      'local_path': filePath,
      'ext': ext,
      if (remoteUrl != null) 'remote_url': remoteUrl,
    });
    return filePath;
  }

  Future<void> _deleteLocalCacheByKey(String cacheKey) async {
    await _ensureInitialized();
    final entry = _cacheBox?.get(cacheKey);
    if (!kIsWeb && entry != null) {
      final path = entry['local_path'] as String?;
      if (path != null) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } else if (!kIsWeb && _imagesDirPath != null) {
      for (final ext in const ['jpg', 'jpeg', 'png', 'webp', 'gif']) {
        final file = File('$_imagesDirPath/$cacheKey.$ext');
        if (await file.exists()) {
          await file.delete();
        }
      }
    }
    await _cacheBox?.delete(cacheKey);
  }

  Future<void> _deleteLocalCacheForUrl(String url) async {
    await _deleteLocalCacheByKey(_urlCacheKey(url));
  }

  /// Returns locally cached image bytes for [expectedRemoteUrl] (or [itemUuid]
  /// when an offline upload is pending).
  Future<Uint8List?> getLocalImageBytes(
    String? itemUuid, {
    String? expectedRemoteUrl,
  }) async {
    await _ensureInitialized();

    // 1. Check URL-keyed cache first
    if (expectedRemoteUrl != null && expectedRemoteUrl.isNotEmpty) {
      final urlKey = _urlCacheKey(expectedRemoteUrl);
      final entry = _cacheBox?.get(urlKey);
      if (entry != null) {
        if (kIsWeb) {
          final b64 = entry['base64'] as String?;
          if (b64 != null && b64.isNotEmpty) return base64Decode(b64);
        } else {
          final localPath = entry['local_path'] as String?;
          if (localPath != null && localPath.isNotEmpty) {
            final file = File(localPath);
            if (await file.exists()) return await file.readAsBytes();
          }
        }
      } else if (!kIsWeb && _imagesDirPath != null) {
        final ext = _extFromUrl(expectedRemoteUrl);
        final file = File('$_imagesDirPath/$urlKey.$ext');
        if (await file.exists()) return await file.readAsBytes();
      }
    }

    // 2. Fallback: check if there is a pending offline upload for this itemUuid
    //    Prefer the entry marked is_primary == true.
    if (itemUuid != null && itemUuid.isNotEmpty && _pendingBox != null) {
      Map? fallbackEntry;
      for (final key in _pendingBox!.keys) {
        final raw = _pendingBox!.get(key);
        if (raw == null) continue;
        if (raw['item_uuid'] == itemUuid && raw['action'] == 'upload') {
          if (raw['is_primary'] == true) {
            fallbackEntry = raw;
            break;
          }
          fallbackEntry ??= raw;
        }
      }
      if (fallbackEntry != null) {
        if (kIsWeb) {
          final b64 = fallbackEntry['base64'] as String?;
          if (b64 != null && b64.isNotEmpty) return base64Decode(b64);
        } else {
          final path = fallbackEntry['local_path'] as String?;
          if (path != null && path.isNotEmpty) {
            final file = File(path);
            if (await file.exists()) return await file.readAsBytes();
          }
        }
      }
    }

    return null;
  }

  /// Returns all locally pending (offline) image bytes for [itemUuid],
  /// with the primary pending image first.
  Future<List<Uint8List>> getPendingUploadBytes(String itemUuid) async {
    await _ensureInitialized();
    final primaryBytes = <Uint8List>[];
    final otherBytes = <Uint8List>[];
    if (_pendingBox == null) return primaryBytes;
    for (final key in _pendingBox!.keys) {
      final raw = _pendingBox!.get(key);
      if (raw == null) continue;
      if (raw['item_uuid'] == itemUuid && raw['action'] == 'upload') {
        Uint8List? bytes;
        if (kIsWeb) {
          final b64 = raw['base64'] as String?;
          if (b64 != null && b64.isNotEmpty) {
            bytes = base64Decode(b64);
          }
        } else {
          final path = raw['local_path'] as String?;
          if (path != null && path.isNotEmpty) {
            final file = File(path);
            if (await file.exists()) {
              bytes = await file.readAsBytes();
            }
          }
        }
        if (bytes != null) {
          if (raw['is_primary'] == true) {
            primaryBytes.add(bytes);
          } else {
            otherBytes.add(bytes);
          }
        }
      }
    }
    return [...primaryBytes, ...otherBytes];
  }

  /// Downloads [remoteUrl] in the background and caches it locally for offline use.
  Future<Uint8List?> cacheRemoteImage(
    String? itemUuid,
    String remoteUrl,
  ) async {
    if (remoteUrl.isEmpty || _inFlightDownloads.contains(remoteUrl)) {
      return null;
    }
    _inFlightDownloads.add(remoteUrl);
    try {
      await _ensureInitialized();
      final response = await http.get(Uri.parse(remoteUrl));
      if (response.statusCode == 200 &&
          response.bodyBytes.isNotEmpty) {
        final ext = _extFromUrl(remoteUrl);
        final urlKey = _urlCacheKey(remoteUrl);
        await _saveBytesLocally(
          urlKey,
          response.bodyBytes,
          ext,
          remoteUrl: remoteUrl,
        );
        return response.bodyBytes;
      }
    } catch (e) {
      await mainLocalLog('Failed to cache item image $remoteUrl: $e');
    } finally {
      _inFlightDownloads.remove(remoteUrl);
    }
    return null;
  }

  /// Saves, uploads, replaces, and deletes images for an item on create/edit.
  /// Any removed or replaced URLs are deleted from Supabase Storage (or queued
  /// for deletion if offline) so no unused images remain in storage.
  Future<ItemImagesSaveResult> syncItemImagesForSave({
    required String itemUuid,
    required int shopId,
    required bool isStorage,
    bool isRoom = false,
    required List<ItemImageDraft> drafts,
    required List<String> originalUrls,
  }) async {
    // Fast-path: nothing to upload, delete, or reorder (e.g. when use_item_images is off)
    final hasPicked = drafts.any((d) => d.pickedImage != null);
    final draftUrls = drafts
        .map((d) => d.existingUrl)
        .whereType<String>()
        .where((u) => u.isNotEmpty)
        .toList();
    if (!hasPicked &&
        draftUrls.length == originalUrls.length &&
        Set<String>.from(draftUrls).containsAll(originalUrls)) {
      if (draftUrls.isEmpty) {
        return const ItemImagesSaveResult(
          primaryImageUrl: null,
          imageUrls: [],
        );
      }
      final primaryDraft = drafts.where((d) => d.isPrimary).firstOrNull;
      final primaryUrl = primaryDraft?.existingUrl ?? draftUrls.first;
      if (primaryUrl == originalUrls.first) {
        return ItemImagesSaveResult(
          primaryImageUrl: primaryUrl,
          imageUrls: originalUrls,
        );
      }
    }

    await _ensureInitialized();
    final isOnline = await ConnectivityProvider().isOnline();

    // 1. Identify kept URLs and delete any removed/replaced original URLs
    final keptUrls = drafts
        .map((d) => d.existingUrl)
        .whereType<String>()
        .where((u) => u.isNotEmpty)
        .toSet();

    // Cancel any obsolete pending offline uploads for this item whose draft
    // was removed before syncing so they aren't uploaded as orphan files.
    if (_pendingBox != null) {
      final activeUploadKeys = {
        for (final d in drafts)
          if (d.pickedImage != null) 'upload::$itemUuid::${d.id}',
      };
      for (final key in _pendingBox!.keys.toList()) {
        final raw = _pendingBox!.get(key);
        if (raw != null &&
            raw['item_uuid'] == itemUuid &&
            raw['action'] == 'upload' &&
            !activeUploadKeys.contains(key)) {
          final localKey = raw['local_key'] as String?;
          if (localKey != null) await _deleteLocalCacheByKey(localKey);
          await _pendingBox!.delete(key);
        }
      }
    }

    for (final oldUrl in originalUrls) {
      if (oldUrl.isNotEmpty && !keptUrls.contains(oldUrl)) {
        await _deleteLocalCacheForUrl(oldUrl);
        if (isOnline) {
          await deleteFromSupabaseStorage(oldUrl);
        } else {
          final delKey = 'delete::$itemUuid::${_urlCacheKey(oldUrl)}';
          await _pendingBox?.put(delKey, {
            'item_uuid': itemUuid,
            'shop_id': shopId,
            'is_storage': isStorage,
            'is_room': isRoom,
            'action': 'delete',
            'target_url': oldUrl,
          });
        }
      }
    }

    // 2. Process all drafts (existing URLs + newly picked images)
    final finalUrls = <String>[];
    String? primaryUrl;

    for (var i = 0; i < drafts.length; i++) {
      final draft = drafts[i];
      if (draft.pickedImage != null) {
        final picked = draft.pickedImage!;
        final pendingKey = 'upload::$itemUuid::${draft.id}';
        final localKey = 'pending_${itemUuid}_${draft.id}';
        final localPath = await _saveBytesLocally(
          localKey,
          picked.bytes,
          picked.ext,
        );

        String? uploadedUrl;
        if (isOnline) {
          try {
            uploadedUrl = await _uploadToSupabase(
              itemUuid: itemUuid,
              shopId: shopId,
              isStorage: isStorage,
              isRoom: isRoom,
              bytes: picked.bytes,
              ext: picked.ext,
              suffix: '$i',
            );
            // Cache under the permanent URL key and remove temp local key
            await _saveBytesLocally(
              _urlCacheKey(uploadedUrl),
              picked.bytes,
              picked.ext,
              remoteUrl: uploadedUrl,
            );
            await _deleteLocalCacheByKey(localKey);
            await _pendingBox?.delete(pendingKey);
          } catch (e) {
            await mainLocalLog(
              'Online item image upload failed, queueing offline: $e',
            );
          }
        }

        if (uploadedUrl != null) {
          finalUrls.add(uploadedUrl);
          if (draft.isPrimary) primaryUrl = uploadedUrl;
        } else {
          await _pendingBox?.put(pendingKey, {
            'item_uuid': itemUuid,
            'shop_id': shopId,
            'is_storage': isStorage,
            'is_room': isRoom,
            'action': 'upload',
            'ext': picked.ext,
            'local_key': localKey,
            'is_primary': draft.isPrimary,
            if (localPath != null) 'local_path': localPath,
            if (kIsWeb) 'base64': base64Encode(picked.bytes),
          });
        }
      } else if (draft.existingUrl != null &&
          draft.existingUrl!.isNotEmpty) {
        finalUrls.add(draft.existingUrl!);
        if (draft.isPrimary) primaryUrl = draft.existingUrl!;
      }
    }

    // If only one image exists (or primary wasn't explicitly set), use first
    if (finalUrls.isNotEmpty) {
      if (finalUrls.length == 1 || primaryUrl == null) {
        primaryUrl = finalUrls.first;
      }
      // Put primary URL first so effectiveImageUrls order is consistent
      finalUrls.remove(primaryUrl);
      finalUrls.insert(0, primaryUrl);
    }

    return ItemImagesSaveResult(
      primaryImageUrl: primaryUrl,
      imageUrls: finalUrls,
    );
  }

  /// Removes ALL images for an item (e.g. when the item itself is deleted).
  Future<void> removeAllItemImages({
    required String itemUuid,
    required int shopId,
    required bool isStorage,
    bool isRoom = false,
    required List<String> urls,
  }) async {
    await _ensureInitialized();
    final isOnline = await ConnectivityProvider().isOnline();

    // Cancel any pending offline uploads for this item
    if (_pendingBox != null) {
      final keys = _pendingBox!.keys.toList();
      for (final key in keys) {
        final raw = _pendingBox!.get(key);
        if (raw != null &&
            raw['item_uuid'] == itemUuid &&
            raw['action'] == 'upload') {
          final localKey = raw['local_key'] as String?;
          if (localKey != null) {
            await _deleteLocalCacheByKey(localKey);
          }
          await _pendingBox!.delete(key);
        }
      }
    }

    for (final url in urls) {
      if (url.isEmpty) continue;
      await _deleteLocalCacheForUrl(url);
      if (isOnline) {
        await deleteFromSupabaseStorage(url);
      } else {
        final delKey = 'delete::$itemUuid::${_urlCacheKey(url)}';
        await _pendingBox?.put(delKey, {
          'item_uuid': itemUuid,
          'shop_id': shopId,
          'is_storage': isStorage,
          'is_room': isRoom,
          'action': 'delete',
          'target_url': url,
        });
      }
    }
  }

  Future<String> _uploadToSupabase({
    required String itemUuid,
    required int shopId,
    required bool isStorage,
    bool isRoom = false,
    required Uint8List bytes,
    required String ext,
    String suffix = '0',
  }) async {
    final folder =
        isRoom ? 'rooms' : (isStorage ? 'storage_products' : 'products');
    final storagePath =
        '$folder/$shopId/$itemUuid-${DateTime.now().millisecondsSinceEpoch}-$suffix.$ext';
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
    bool isRoom = false,
    required Future<void> Function(
      String itemUuid,
      String? newPrimaryUrl,
      List<String> addedUrls,
      List<String> removedUrls,
    )
    onItemImagesSynced,
  }) async {
    await _ensureInitialized();
    final isOnline = await ConnectivityProvider().isOnline();
    if (!isOnline || _pendingBox == null || _pendingBox!.isEmpty) {
      return;
    }

    final addedByItem = <String, List<String>>{};
    final removedByItem = <String, List<String>>{};
    final primaryByItem = <String, String?>{};

    final keys = _pendingBox!.keys.toList();
    var idx = 0;
    for (final key in keys) {
      final raw = _pendingBox!.get(key);
      if (raw == null) continue;
      final entry = Map<String, dynamic>.from(raw);
      if ((entry['is_storage'] as bool? ?? false) != isStorage ||
          (entry['is_room'] as bool? ?? false) != isRoom) {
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
        if (action == 'delete') {
          final targetUrl =
              (entry['target_url'] ?? entry['previous_url']) as String?;
          await deleteFromSupabaseStorage(targetUrl);
          if (targetUrl != null && targetUrl.isNotEmpty) {
            removedByItem.putIfAbsent(itemUuid, () => []).add(targetUrl);
          }
          await _pendingBox!.delete(key);
        } else if (action == 'upload') {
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
            isRoom: isRoom,
            bytes: bytes,
            ext: ext,
            suffix: '${idx++}',
          );

          await _saveBytesLocally(
            _urlCacheKey(publicUrl),
            bytes,
            ext,
            remoteUrl: publicUrl,
          );
          final localKey = entry['local_key'] as String?;
          if (localKey != null) {
            await _deleteLocalCacheByKey(localKey);
          }

          addedByItem.putIfAbsent(itemUuid, () => []).add(publicUrl);
          if (entry['is_primary'] == true) {
            primaryByItem[itemUuid] = publicUrl;
          }
          await _pendingBox!.delete(key);
        }
      } catch (e) {
        await mainLocalLog(
          'Pending item image sync failed for $itemUuid: $e',
        );
      }
    }

    final affectedItems = {
      ...addedByItem.keys,
      ...removedByItem.keys,
    };
    for (final itemUuid in affectedItems) {
      await onItemImagesSynced(
        itemUuid,
        primaryByItem[itemUuid],
        addedByItem[itemUuid] ?? const [],
        removedByItem[itemUuid] ?? const [],
      );
    }
  }
}
