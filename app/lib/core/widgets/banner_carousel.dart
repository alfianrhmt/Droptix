import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import 'empty_state.dart';
import 'event_poster.dart';

/// Model data banner editorial di Home.
class BannerItem {
  const BannerItem({
    this.imageUrl = '',
    this.assetPath,
    required this.eventName,
    this.eyebrow,
    this.subtitle,
    this.keyword,
    this.targetAction,
    this.appBanner,
  });

  final String imageUrl;
  final String? assetPath;
  final String eventName;
  final String? eyebrow;
  final String? subtitle;
  final String? keyword;
  final String? targetAction;
  final dynamic appBanner;
}

/// Carousel banner editorial full-width ramping (tinggi 140px) bergaya Do512:
/// foto sinematik penuh + tipografi minimalis di kiri bawah (tanpa kotak tombol/badge)
/// serta indikator titik bulat halus di pojok kanan bawah.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({
    super.key,
    required this.items,
    this.onTap,
  });

  final List<BannerItem> items;
  final void Function(BannerItem)? onTap;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final PageController _ctrl = PageController();
  int _page = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items.take(5).toList();
    if (items.isEmpty) {
      return const SizedBox(
        height: 140,
        child: EmptyState(
          icon: Icons.image_not_supported_outlined,
          message: 'Tidak ada banner tersedia.',
        ),
      );
    }

    return SizedBox(
      height: 140,
      child: Stack(
        children: [
          PageView.builder(
            controller: _ctrl,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              final item = items[i];
              return Semantics(
                label: item.eventName,
                button: true,
                child: GestureDetector(
                  onTap: () => widget.onTap?.call(item),
                  behavior: HitTestBehavior.opaque,
                  child: _EditorialBannerSlide(item: item),
                ),
              );
            },
          ),
          if (items.length > 1)
            Positioned(
              right: AppSpacing.screenH,
              bottom: 12,
              child: IgnorePointer(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(items.length, (i) {
                    final active = _page == i;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(left: 5),
                      width: active ? 14 : 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.primary
                            : AppColors.textPrimary.withAlpha(110),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                    );
                  }),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditorialBannerSlide extends StatelessWidget {
  const _EditorialBannerSlide({required this.item});
  final BannerItem item;

  @override
  Widget build(BuildContext context) {
    final banner = item.appBanner;
    final title = (banner != null && (banner.title as String?)?.isNotEmpty == true)
        ? banner.title as String
        : item.eventName;
    final eyebrow = item.eyebrow ??
        (banner != null ? banner.badge as String? : null);
    final subtitle = item.subtitle ??
        (banner != null ? banner.subtitle as String? : null);

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildBackgroundImage(),

        // Scrim gelap lembut dari kiri & bawah agar teks minimalis terbaca tajam
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              stops: const [0.0, 0.58, 1.0],
              colors: [
                AppColors.bg.withAlpha(225),
                AppColors.bg.withAlpha(140),
                Colors.transparent,
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.55, 1.0],
              colors: [
                Colors.transparent,
                AppColors.bg.withAlpha(70),
                AppColors.bg.withAlpha(215),
              ],
            ),
          ),
        ),

        // Tipografi editorial minimalis di kiri bawah (gaya Do512)
        Positioned(
          left: AppSpacing.screenH,
          right: 76,
          bottom: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.18,
                  letterSpacing: -0.3,
                ),
              ),
              if (eyebrow != null && eyebrow.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  eyebrow.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    letterSpacing: 0.9,
                    height: 1.1,
                  ),
                ),
              ],
              if (subtitle != null && subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.textPrimary.withAlpha(185),
                    height: 1.2,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBackgroundImage() {
    if (item.assetPath != null && item.assetPath!.isNotEmpty) {
      return Image.asset(
        item.assetPath!,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }

    final banner = item.appBanner;
    String? rawUrl = item.imageUrl;
    if (banner != null) {
      final bUrl = banner.imageUrl as String?;
      if (bUrl != null && bUrl.isNotEmpty) {
        rawUrl = bUrl;
      }
    }
    final resolvedUrl = EventPoster.resolveUrl(rawUrl);
    if (resolvedUrl == null) return _fallback();

    return Image.network(
      resolvedUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => _fallback(),
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : _fallback(),
    );
  }

  Widget _fallback() {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF143035),
            Color(0xFF0A1418),
          ],
        ),
      ),
    );
  }
}
