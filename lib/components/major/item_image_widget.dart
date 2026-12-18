import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/services/item_image_service.dart';

class LargeViewImageEntry {
  final Uint8List? bytes;
  final String? imageUrl;
  final bool isPrimary;

  const LargeViewImageEntry({
    this.bytes,
    this.imageUrl,
    this.isPrimary = false,
  });

  bool get hasContent =>
      bytes != null ||
      (imageUrl != null && imageUrl!.isNotEmpty);
}

/// Opens a modal dialog showing the item image(s) enlarged with Next/Previous
/// navigation and zoom/pan support.
void showFullItemImageDialog(
  BuildContext context, {
  String? itemName,
  Uint8List? bytes,
  String? imageUrl,
  List<String> imageUrls = const [],
  List<LargeViewImageEntry>? entries,
  int initialIndex = 0,
  void Function(int index)? onPageChanged,
  VoidCallback? onClose,
}) {
  final List<LargeViewImageEntry> items = [];
  if (entries != null && entries.isNotEmpty) {
    items.addAll(entries.where((e) => e.hasContent));
  } else if (imageUrls.isNotEmpty) {
    for (var i = 0; i < imageUrls.length; i++) {
      final url = imageUrls[i];
      if (url.isNotEmpty) {
        items.add(
          LargeViewImageEntry(
            imageUrl: url,
            bytes: (i == initialIndex) ? bytes : null,
            isPrimary: i == 0,
          ),
        );
      }
    }
  } else if (bytes != null ||
      (imageUrl != null && imageUrl.isNotEmpty)) {
    items.add(
      LargeViewImageEntry(
        bytes: bytes,
        imageUrl: imageUrl,
        isPrimary: true,
      ),
    );
  }

  if (items.isEmpty) return;

  final safeInitial = initialIndex.clamp(
    0,
    items.length - 1,
  );

  showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (dialogContext) {
      return _LargeImageViewerDialog(
        items: items,
        initialIndex: safeInitial,
        itemName: itemName,
        onPageChanged: onPageChanged,
        onClose: onClose,
      );
    },
  );
}

class _LargeImageViewerDialog extends StatefulWidget {
  final List<LargeViewImageEntry> items;
  final int initialIndex;
  final String? itemName;
  final void Function(int index)? onPageChanged;
  final VoidCallback? onClose;

  const _LargeImageViewerDialog({
    required this.items,
    required this.initialIndex,
    this.itemName,
    this.onPageChanged,
    this.onClose,
  });

  @override
  State<_LargeImageViewerDialog> createState() =>
      _LargeImageViewerDialogState();
}

class _LargeImageViewerDialogState
    extends State<_LargeImageViewerDialog> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(
      initialPage: widget.initialIndex,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncAltGallery(_currentIndex);
    });
  }

  @override
  void dispose() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      returnMultiDisplayProvider().clearHotelView();
    }
    _pageController.dispose();
    super.dispose();
  }

  void _syncAltGallery(int index) {
    if (widget.onPageChanged != null) {
      widget.onPageChanged!(index);
      return;
    }
    final entries = [
      for (final item in widget.items)
        {
          'url': item.imageUrl ?? '',
          if (item.bytes != null)
            'bytes': base64Encode(item.bytes!),
        },
    ];
    if (entries.isEmpty) return;
    final title =
        (widget.itemName != null &&
                widget.itemName!.trim().isNotEmpty)
            ? widget.itemName!.trim()
            : 'Photos';
    returnMultiDisplayProvider().showHotelView({
      'mode': 'room_gallery',
      'window_title': title,
      'room_name': title,
      'entries': entries,
      'images': [
        for (final item in widget.items)
          item.imageUrl ?? '',
      ],
      'current_index': index.clamp(0, entries.length - 1),
    });
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.items.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    final hasMultiple = total > 1;
    final current = widget.items[_currentIndex];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        constraints: const BoxConstraints(
          maxWidth: 760,
          maxHeight: 740,
        ),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              color: Colors.black87,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (widget.itemName != null &&
                            widget.itemName!.isNotEmpty)
                          Flexible(
                            child: Text(
                              widget.itemName!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                            ),
                          ),
                        if (hasMultiple) ...[
                          const SizedBox(width: 10),
                          Container(
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                            decoration: BoxDecoration(
                              color: Colors.white12,
                              borderRadius:
                                  BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_currentIndex + 1} / $total',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (current.isPrimary) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                              decoration: BoxDecoration(
                                color:
                                    Colors.amber.shade700,
                                borderRadius:
                                    BorderRadius.circular(
                                      12,
                                    ),
                              ),
                              child: const Text(
                                'Primary',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed:
                        () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                    ),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Flexible(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    height: 520,
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: total,
                      onPageChanged: (idx) {
                        setState(() {
                          _currentIndex = idx;
                        });
                        _syncAltGallery(idx);
                      },
                      itemBuilder: (context, index) {
                        final entry = widget.items[index];
                        return InteractiveViewer(
                          minScale: 0.8,
                          maxScale: 4.0,
                          child: Center(
                            child:
                                entry.bytes != null
                                    ? Image.memory(
                                      entry.bytes!,
                                      fit: BoxFit.contain,
                                    )
                                    : Image.network(
                                      entry.imageUrl!,
                                      fit: BoxFit.contain,
                                      loadingBuilder: (
                                        context,
                                        child,
                                        progress,
                                      ) {
                                        if (progress ==
                                            null)
                                          return child;
                                        return const Center(
                                          child: CircularProgressIndicator(
                                            color:
                                                Colors
                                                    .white70,
                                          ),
                                        );
                                      },
                                      errorBuilder:
                                          (
                                            _,
                                            __,
                                            ___,
                                          ) => const Padding(
                                            padding:
                                                EdgeInsets.all(
                                                  40,
                                                ),
                                            child: Icon(
                                              Icons
                                                  .image_not_supported_outlined,
                                              color:
                                                  Colors
                                                      .white54,
                                              size: 64,
                                            ),
                                          ),
                                    ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (hasMultiple && _currentIndex > 0)
                    Positioned(
                      left: 10,
                      child: IconButton(
                        onPressed:
                            () => _goTo(_currentIndex - 1),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        tooltip: 'Previous',
                        icon: const Icon(
                          Icons.chevron_left,
                          size: 30,
                        ),
                      ),
                    ),
                  if (hasMultiple &&
                      _currentIndex < total - 1)
                    Positioned(
                      right: 10,
                      child: IconButton(
                        onPressed:
                            () => _goTo(_currentIndex + 1),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        tooltip: 'Next',
                        icon: const Icon(
                          Icons.chevron_right,
                          size: 30,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (hasMultiple)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                color: Colors.black87,
                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed:
                          _currentIndex > 0
                              ? () =>
                                  _goTo(_currentIndex - 1)
                              : null,
                      icon: const Icon(
                        Icons.arrow_back_ios,
                        size: 14,
                      ),
                      label: const Text('Previous'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor:
                            Colors.white30,
                      ),
                    ),
                    const SizedBox(width: 24),
                    TextButton.icon(
                      onPressed:
                          _currentIndex < total - 1
                              ? () =>
                                  _goTo(_currentIndex + 1)
                              : null,
                      icon: const Text('Next'),
                      label: const Icon(
                        Icons.arrow_forward_ios,
                        size: 14,
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor:
                            Colors.white30,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Displays a product or storage product primary image from local cache or network,
/// falling back to a "no image" icon when unavailable.
/// Clicking an available image opens the Large View (with Next/Previous when
/// [allImageUrls] has multiple images).
class ItemImageWidget extends StatefulWidget {
  final String? itemUuid;
  final String? imageUrl;
  final List<String> allImageUrls;
  final String? itemName;
  final double width;
  final double height;
  final double borderRadius;
  final Color? backgroundColor;
  final IconData fallbackIcon;
  final double iconSize;
  final bool enableClickToEnlarge;

  const ItemImageWidget({
    super.key,
    required this.itemUuid,
    required this.imageUrl,
    this.allImageUrls = const [],
    this.itemName,
    this.width = 45,
    this.height = 50,
    this.borderRadius = 5,
    this.backgroundColor,
    this.fallbackIcon = Icons.image_not_supported_outlined,
    this.iconSize = 20,
    this.enableClickToEnlarge = true,
  });

  @override
  State<ItemImageWidget> createState() =>
      _ItemImageWidgetState();
}

class _ItemImageWidgetState extends State<ItemImageWidget> {
  Uint8List? _localBytes;
  bool _cacheTriggered = false;

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  @override
  void didUpdateWidget(
    covariant ItemImageWidget oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemUuid != widget.itemUuid ||
        oldWidget.imageUrl != widget.imageUrl) {
      _cacheTriggered = false;
      _loadLocal();
    }
  }

  Future<void> _loadLocal() async {
    final uuid = widget.itemUuid;
    final url = widget.imageUrl;
    if ((uuid == null || uuid.isEmpty) &&
        (url == null || url.isEmpty)) {
      if (mounted) {
        setState(() {
          _localBytes = null;
        });
      }
      return;
    }

    final bytes = await ItemImageService()
        .getLocalImageBytes(uuid, expectedRemoteUrl: url);
    if (mounted) {
      setState(() {
        _localBytes = bytes;
      });
    }

    if (bytes == null &&
        !_cacheTriggered &&
        url != null &&
        url.isNotEmpty) {
      _cacheTriggered = true;
      final downloaded = await ItemImageService()
          .cacheRemoteImage(uuid, url);
      if (downloaded != null && mounted) {
        setState(() {
          _localBytes = downloaded;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUrl =
        widget.imageUrl != null &&
        widget.imageUrl!.isNotEmpty;
    final hasImage = _localBytes != null || hasUrl;

    Widget content;
    if (_localBytes != null) {
      content = Image.memory(
        _localBytes!,
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
      );
    } else if (hasUrl) {
      content = Image.network(
        widget.imageUrl!,
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.grey.shade400,
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => _buildNoImageIcon(),
      );
    } else {
      content = _buildNoImageIcon();
    }

    final multiCount = widget.allImageUrls.length;
    final box = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          widget.borderRadius,
        ),
        color:
            widget.backgroundColor ?? Colors.grey.shade200,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          if (multiCount > 1)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$multiCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (hasImage && widget.enableClickToEnlarge) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            final urls =
                widget.allImageUrls.isNotEmpty
                    ? widget.allImageUrls
                    : (hasUrl
                        ? [widget.imageUrl!]
                        : <String>[]);

            List<LargeViewImageEntry>? combinedEntries;
            if (widget.itemUuid != null &&
                widget.itemUuid!.isNotEmpty) {
              final pendingBytes = await ItemImageService()
                  .getPendingUploadBytes(widget.itemUuid!);
              if (pendingBytes.isNotEmpty) {
                combinedEntries = [
                  for (var i = 0; i < urls.length; i++)
                    LargeViewImageEntry(
                      imageUrl: urls[i],
                      isPrimary: i == 0,
                    ),
                  for (
                    var i = 0;
                    i < pendingBytes.length;
                    i++
                  )
                    LargeViewImageEntry(
                      bytes: pendingBytes[i],
                      isPrimary: urls.isEmpty && i == 0,
                    ),
                ];
              }
            }

            if (!context.mounted) return;
            showFullItemImageDialog(
              context,
              itemName: widget.itemName,
              bytes: _localBytes,
              imageUrl: widget.imageUrl,
              imageUrls: urls,
              entries: combinedEntries,
            );
          },
          child: box,
        ),
      );
    }

    return box;
  }

  Widget _buildNoImageIcon() {
    return Center(
      child: Icon(
        widget.fallbackIcon,
        size: widget.iconSize,
        color: Colors.grey.shade500,
      ),
    );
  }
}

/// Multi-image picker section shown on Add/Edit Product and Storage Product pages
/// when "Use Item Images" is enabled on the shop.
/// Respects plan limits: Gold (4), Silver (3), Premium (1).
class ItemImagePickerSection extends StatelessWidget {
  final String? itemUuid;
  final String? itemName;
  final List<ItemImageDraft> drafts;
  final ValueChanged<List<ItemImageDraft>> onDraftsChanged;
  final bool ignoreItemImagesSetting;

  const ItemImagePickerSection({
    super.key,
    required this.itemUuid,
    this.itemName,
    required this.drafts,
    required this.onDraftsChanged,
    this.ignoreItemImagesSetting = false,
  });

  List<LargeViewImageEntry> _buildLargeViewEntries() {
    return drafts.map((d) {
      return LargeViewImageEntry(
        bytes: d.pickedImage?.bytes,
        imageUrl: d.existingUrl,
        isPrimary: d.isPrimary,
      );
    }).toList();
  }

  void _setPrimary(int index) {
    final updated = <ItemImageDraft>[];
    for (var i = 0; i < drafts.length; i++) {
      updated.add(
        drafts[i].copyWith(isPrimary: i == index),
      );
    }
    onDraftsChanged(updated);
  }

  void _removeAt(int index) {
    final updated = List<ItemImageDraft>.from(drafts)
      ..removeAt(index);
    if (updated.isNotEmpty &&
        !updated.any((d) => d.isPrimary)) {
      updated[0] = updated[0].copyWith(isPrimary: true);
    }
    onDraftsChanged(updated);
  }

  Future<void> _replaceAt(
    BuildContext context,
    int index,
  ) async {
    final picked = await ItemImageService().pickImage();
    if (picked == null) return;
    final updated = List<ItemImageDraft>.from(drafts);
    updated[index] = ItemImageDraft(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      pickedImage: picked,
      isPrimary: drafts[index].isPrimary,
    );
    onDraftsChanged(updated);
  }

  Future<void> _addImages(
    BuildContext context,
    int maxImages,
  ) async {
    final remaining = maxImages - drafts.length;
    if (remaining <= 0) return;
    final pickedList = await ItemImageService()
        .pickMultipleImages(maxRemaining: remaining);
    if (pickedList.isEmpty) return;

    final updated = List<ItemImageDraft>.from(drafts);
    final hasPrimary = updated.any((d) => d.isPrimary);
    for (var i = 0; i < pickedList.length; i++) {
      updated.add(
        ItemImageDraft(
          id: '${DateTime.now().microsecondsSinceEpoch}_$i',
          pickedImage: pickedList[i],
          isPrimary:
              !hasPrimary && updated.isEmpty && i == 0,
        ),
      );
    }
    if (updated.length == 1) {
      updated[0] = updated[0].copyWith(isPrimary: true);
    }
    onDraftsChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final shopProvider = returnShopProvider(
      context: context,
    );
    if (!ignoreItemImagesSetting &&
        !shopProvider.isUseItemImagesEnabled()) {
      return const SizedBox.shrink();
    }

    final theme = returnTheme(context);
    final canUpload = GeneralSettingsAuthAction()
        .useItemImagesAction(context: context);
    final maxImages =
        GeneralSettingsAuthAction().maxItemImagesAllowed();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SubWrapper(
        isVisible: !canUpload,
        mainWidget: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Item Images (${drafts.length}/$maxImages)',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (drafts.length < maxImages)
                    OutlinedButton.icon(
                      onPressed: () {
                        GeneralSettingsAuthAction()
                            .useItemImagesAction(
                              context: context,
                              action:
                                  () => _addImages(
                                    context,
                                    maxImages,
                                  ),
                            );
                      },
                      icon: const Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 16,
                      ),
                      label: Text(
                        drafts.isEmpty
                            ? 'Upload Image'
                            : 'Add Image',
                        style: const TextStyle(
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                drafts.isEmpty
                    ? 'Upload up to $maxImages image${maxImages == 1 ? '' : 's'} on your plan.'
                    : 'Tap an image to preview. ${drafts.length > 1 ? 'Select a primary image for tiles.' : ''}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
              if (drafts.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(drafts.length, (
                    index,
                  ) {
                    final draft = drafts[index];
                    return Container(
                      width: 104,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(
                          8,
                        ),
                        border: Border.all(
                          color:
                              draft.isPrimary
                                  ? theme
                                      .lightModeColor
                                      .prColor250
                                  : Colors.grey.shade300,
                          width: draft.isPrimary ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (draft.pickedImage != null)
                            MouseRegion(
                              cursor:
                                  SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap:
                                    () => showFullItemImageDialog(
                                      context,
                                      itemName: itemName,
                                      entries:
                                          _buildLargeViewEntries(),
                                      initialIndex: index,
                                    ),
                                child: Container(
                                  width: 90,
                                  height: 76,
                                  decoration: BoxDecoration(
                                    borderRadius:
                                        BorderRadius.circular(
                                          6,
                                        ),
                                    color:
                                        Colors
                                            .grey
                                            .shade200,
                                  ),
                                  clipBehavior:
                                      Clip.antiAlias,
                                  child: Image.memory(
                                    draft
                                        .pickedImage!
                                        .bytes,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            )
                          else
                            MouseRegion(
                              cursor:
                                  SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap:
                                    () => showFullItemImageDialog(
                                      context,
                                      itemName: itemName,
                                      entries:
                                          _buildLargeViewEntries(),
                                      initialIndex: index,
                                    ),
                                child: ItemImageWidget(
                                  itemUuid: itemUuid,
                                  imageUrl:
                                      draft.existingUrl,
                                  itemName: itemName,
                                  width: 90,
                                  height: 76,
                                  borderRadius: 6,
                                  enableClickToEnlarge:
                                      false,
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          if (draft.isPrimary)
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                              decoration: BoxDecoration(
                                color: theme
                                    .lightModeColor
                                    .prColor250
                                    .withValues(
                                      alpha: 0.12,
                                    ),
                                borderRadius:
                                    BorderRadius.circular(
                                      4,
                                    ),
                              ),
                              child: Text(
                                'Primary',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight:
                                      FontWeight.w600,
                                  color:
                                      theme
                                          .lightModeColor
                                          .prColor250,
                                ),
                              ),
                            )
                          else
                            InkWell(
                              onTap:
                                  () => _setPrimary(index),
                              child: Text(
                                'Set Primary',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight:
                                      FontWeight.w600,
                                  color:
                                      Colors.grey.shade700,
                                  decoration:
                                      TextDecoration
                                          .underline,
                                ),
                              ),
                            ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment
                                    .spaceEvenly,
                            children: [
                              InkWell(
                                onTap:
                                    () => _replaceAt(
                                      context,
                                      index,
                                    ),
                                child: Tooltip(
                                  message: 'Replace',
                                  child: Icon(
                                    Icons.swap_horiz,
                                    size: 16,
                                    color:
                                        Colors
                                            .grey
                                            .shade700,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap:
                                    () => _removeAt(index),
                                child: Tooltip(
                                  message: 'Remove',
                                  child: Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                    color:
                                        Colors.red.shade600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Top header section for Product Details and Storage Details pages.
/// When "Use Item Images" is enabled, shows the clickable item image on the
/// left with Name and Date Created left-aligned beside it.
/// When disabled, preserves the original centered layout.
class ItemDetailsHeaderSection extends StatelessWidget {
  final String? itemUuid;
  final String? imageUrl;
  final List<String> allImageUrls;
  final String name;
  final String? description;
  final String dateCreatedText;
  final double? nameFontSize;
  final double? dateFontSize;
  final Color? dateColor;
  final Widget? extraSubtitle;

  const ItemDetailsHeaderSection({
    super.key,
    required this.itemUuid,
    required this.imageUrl,
    this.allImageUrls = const [],
    required this.name,
    this.description,
    required this.dateCreatedText,
    this.nameFontSize,
    this.dateFontSize,
    this.dateColor,
    this.extraSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    final useImages =
        returnShopProvider(
          context: context,
        ).isUseItemImagesEnabled();

    final trimmedDescription = description?.trim();
    final hasDescription =
        trimmedDescription != null &&
        trimmedDescription.isNotEmpty;

    if (!useImages) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: nameFontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (hasDescription) ...[
            const SizedBox(height: 4),
            Text(
              trimmedDescription,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: (dateFontSize ?? 13) - 3,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          const SizedBox(height: 2),
          Text(
            dateCreatedText,
            style: TextStyle(
              fontSize: dateFontSize,
              color: dateColor,
              fontWeight: FontWeight.normal,
            ),
          ),
          if (extraSubtitle != null) extraSubtitle!,
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ItemImageWidget(
            itemUuid: itemUuid,
            imageUrl: imageUrl,
            allImageUrls: allImageUrls,
            itemName: name,
            width: 68,
            height: 68,
            borderRadius: 10,
            iconSize: 28,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontSize: nameFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (hasDescription) ...[
                  const SizedBox(height: 3),
                  Text(
                    trimmedDescription,
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontSize: (dateFontSize ?? 13) - 2,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  dateCreatedText,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontSize: dateFontSize,
                    color: dateColor,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                if (extraSubtitle != null) ...[
                  const SizedBox(height: 3),
                  extraSubtitle!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
