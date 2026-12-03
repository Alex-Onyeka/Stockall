import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/services/item_image_service.dart';

/// Opens a modal dialog showing the item image enlarged with zoom/pan support.
void showFullItemImageDialog(
  BuildContext context, {
  String? itemName,
  Uint8List? bytes,
  String? imageUrl,
}) {
  if (bytes == null && (imageUrl == null || imageUrl.isEmpty)) {
    return;
  }
  showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              constraints: const BoxConstraints(
                maxWidth: 720,
                maxHeight: 720,
              ),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (itemName != null && itemName.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      color: Colors.black54,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              itemName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(),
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
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: bytes != null
                          ? Image.memory(
                              bytes,
                              fit: BoxFit.contain,
                            )
                          : Image.network(
                              imageUrl!,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const Padding(
                                padding: EdgeInsets.all(40),
                                child: Icon(
                                  Icons.image_not_supported_outlined,
                                  color: Colors.white54,
                                  size: 64,
                                ),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            if (itemName == null || itemName.isEmpty)
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                  ),
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Displays a product or storage product image from local cache or network,
/// falling back to a "no image" icon when unavailable.
/// Clicking an available image opens an enlarged preview dialog.
class ItemImageWidget extends StatefulWidget {
  final String? itemUuid;
  final String? imageUrl;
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
  State<ItemImageWidget> createState() => _ItemImageWidgetState();
}

class _ItemImageWidgetState extends State<ItemImageWidget> {
  Uint8List? _localBytes;
  bool _loadedLocal = false;
  bool _cacheTriggered = false;

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  @override
  void didUpdateWidget(covariant ItemImageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemUuid != widget.itemUuid ||
        oldWidget.imageUrl != widget.imageUrl) {
      _cacheTriggered = false;
      _loadLocal();
    }
  }

  Future<void> _loadLocal() async {
    final uuid = widget.itemUuid;
    if (uuid == null || uuid.isEmpty) {
      if (mounted) {
        setState(() {
          _localBytes = null;
          _loadedLocal = true;
        });
      }
      return;
    }

    final bytes = await ItemImageService().getLocalImageBytes(
      uuid,
      expectedRemoteUrl: widget.imageUrl,
    );
    if (mounted) {
      setState(() {
        _localBytes = bytes;
        _loadedLocal = true;
      });
    }

    if (bytes == null &&
        !_cacheTriggered &&
        widget.imageUrl != null &&
        widget.imageUrl!.isNotEmpty) {
      _cacheTriggered = true;
      final downloaded = await ItemImageService().cacheRemoteImage(
        uuid,
        widget.imageUrl!,
      );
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
        widget.imageUrl != null && widget.imageUrl!.isNotEmpty;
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
    } else if (!_loadedLocal) {
      content = _buildNoImageIcon();
    } else {
      content = _buildNoImageIcon();
    }

    final box = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        color: widget.backgroundColor ?? Colors.grey.shade200,
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );

    if (hasImage && widget.enableClickToEnlarge) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showFullItemImageDialog(
            context,
            itemName: widget.itemName,
            bytes: _localBytes,
            imageUrl: widget.imageUrl,
          ),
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

/// Image picker section shown on Add/Edit Product and Storage Product pages
/// when "Use Item Images" is enabled on the shop.
class ItemImagePickerSection extends StatelessWidget {
  final String? itemUuid;
  final String? existingImageUrl;
  final String? itemName;
  final PickedItemImage? pickedImage;
  final bool imageRemoved;
  final ValueChanged<PickedItemImage> onImagePicked;
  final VoidCallback onImageRemoved;

  const ItemImagePickerSection({
    super.key,
    required this.itemUuid,
    required this.existingImageUrl,
    this.itemName,
    required this.pickedImage,
    required this.imageRemoved,
    required this.onImagePicked,
    required this.onImageRemoved,
  });

  @override
  Widget build(BuildContext context) {
    final shopProvider = returnShopProvider(context: context);
    if (!shopProvider.isUseItemImagesEnabled()) {
      return const SizedBox.shrink();
    }

    final theme = returnTheme(context);
    final canUpload = GeneralSettingsAuthAction().useItemImagesAction(
      context: context,
    );
    final hasExisting = !imageRemoved &&
        existingImageUrl != null &&
        existingImageUrl!.isNotEmpty;
    final hasImage = pickedImage != null || hasExisting;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SubWrapper(
        isVisible: !canUpload,
        mainWidget: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
              if (pickedImage != null)
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => showFullItemImageDialog(
                      context,
                      itemName: itemName,
                      bytes: pickedImage!.bytes,
                    ),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.grey.shade200,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.memory(
                        pickedImage!.bytes,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                )
              else
                ItemImageWidget(
                  itemUuid: imageRemoved ? null : itemUuid,
                  imageUrl: imageRemoved ? null : existingImageUrl,
                  itemName: itemName,
                  width: 64,
                  height: 64,
                  borderRadius: 8,
                  iconSize: 26,
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Item Image',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasImage
                          ? 'Tap image to preview'
                          : 'Optional product image (Premium+)',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            GeneralSettingsAuthAction()
                                .useItemImagesAction(
                              context: context,
                              action: () async {
                                final picked =
                                    await ItemImageService()
                                        .pickImage();
                                if (picked != null) {
                                  onImagePicked(picked);
                                }
                              },
                            );
                          },
                          icon: const Icon(
                            Icons.upload_outlined,
                            size: 16,
                          ),
                          label: Text(
                            hasImage ? 'Change' : 'Upload Image',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        if (hasImage)
                          TextButton.icon(
                            onPressed: () {
                              GeneralSettingsAuthAction()
                                  .useItemImagesAction(
                                context: context,
                                action: onImageRemoved,
                              );
                            },
                            icon: Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: Colors.red.shade600,
                            ),
                            label: Text(
                              'Remove',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.red.shade600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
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
  final String name;
  final String dateCreatedText;
  final double? nameFontSize;
  final double? dateFontSize;
  final Color? dateColor;
  final Widget? extraSubtitle;

  const ItemDetailsHeaderSection({
    super.key,
    required this.itemUuid,
    required this.imageUrl,
    required this.name,
    required this.dateCreatedText,
    this.nameFontSize,
    this.dateFontSize,
    this.dateColor,
    this.extraSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    final useImages =
        returnShopProvider(context: context).isUseItemImagesEnabled();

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
