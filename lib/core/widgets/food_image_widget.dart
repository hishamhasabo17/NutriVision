import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class FoodImageWidget extends StatelessWidget {
  final List<int>? photoBytes;
  final String? imageUrl;
  final String? assetPath;
  final String emoji;

  final IconData? fallbackIcon;
  final String? fallbackSemanticLabel;

  final double width;
  final double height;
  final double borderRadius;
  final double emojiSize;

  final Color? backgroundColor;
  final BoxFit fit;

  const FoodImageWidget({
    super.key,
    this.photoBytes,
    this.imageUrl,
    this.assetPath,
    this.emoji = '🍽️',
    this.fallbackIcon,
    this.fallbackSemanticLabel,
    this.width = 64,
    this.height = 64,
    this.borderRadius = 16,
    this.emojiSize = 32,
    this.backgroundColor,
    this.fit = BoxFit.cover,
  });

  bool get _hasValidImageUrl {
    final url = imageUrl?.trim();

    if (url == null || url.isEmpty) {
      return false;
    }

    final uri = Uri.tryParse(url);

    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: ColoredBox(
          color: backgroundColor ??
              Theme.of(context).colorScheme.surfaceContainerHighest,
          child: _buildImage(context),
        ),
      ),
    );
  }

  // Priority 1: User-captured meal photo.
  // Preserve the existing image chain for invalid or absent photos.
  Widget _buildImage(BuildContext context) {
    final bytes = photoBytes;

    if (bytes != null &&
        bytes.isNotEmpty &&
        bytes.length <= 40 * 1024 &&
        bytes.every((byte) => byte >= 0 && byte <= 255)) {
      return Image.memory(
        Uint8List.fromList(bytes),
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _buildNetworkImage(context);
        },
      );
    }

    return _buildNetworkImage(context);
  }

  // Priority 2: Original network image.
  Widget _buildNetworkImage(BuildContext context) {
    if (_hasValidImageUrl) {
      return CachedNetworkImage(
        imageUrl: imageUrl!.trim(),
        width: width,
        height: height,
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 200),
        placeholder: (context, url) {
          return _buildLocalImage(context);
        },
        errorWidget: (context, url, error) {
          return _buildLocalImage(context);
        },
      );
    }

    return _buildLocalImage(context);
  }

  // Priority 3: Verified local food image.
  Widget _buildLocalImage(BuildContext context) {
    final path = assetPath?.trim();

    if (path != null && path.isNotEmpty) {
      return Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) {
          return _buildFallback(context);
        },
      );
    }

    return _buildFallback(context);
  }

  // Priority 4: Specific food emoji.
  // Priority 5: Illustrative category icon.
  // Priority 6: Default food placeholder.
  Widget _buildFallback(BuildContext context) {
    final value = emoji.trim();

    final hasSpecificEmoji = value.isNotEmpty &&
        value != '🍽️' &&
        value != '🍽';

    if (hasSpecificEmoji) {
      return _buildEmoji(value);
    }

    final icon = fallbackIcon;

    if (icon != null) {
      return Semantics(
        image: true,
        label: fallbackSemanticLabel,
        child: Center(
          child: Icon(
            icon,
            size: emojiSize,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }

    return _buildEmoji(value.isEmpty ? '🍽️' : value);
  }

  Widget _buildEmoji(String value) {
    return Center(
      child: Text(
        value,
        style: TextStyle(fontSize: emojiSize),
      ),
    );
  }
}
