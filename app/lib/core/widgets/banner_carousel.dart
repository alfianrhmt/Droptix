import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import 'empty_state.dart';
import 'event_poster.dart';

/// Model data banner.
class BannerItem {
  const BannerItem({
    required this.imageUrl,
    required this.eventName,
    this.keyword,
    this.appBanner,
  });
  final String imageUrl;
  final String eventName;
  final String? keyword;
  final dynamic appBanner;
}

/// Carousel slide editorial & promosi aplikasi Droptix di bagian atas Home.
/// Menampilkan foto penuh dengan badge, judul, subjudul, tombol CTA,
/// serta varian triptych poster event.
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
  final PageController _ctrl = PageController(viewportFraction: 0.90);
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
        height: 170,
        child: EmptyState(
          icon: Icons.image_not_supported_outlined,
          message: 'Tidak ada banner tersedia.',
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 172,
          child: PageView.builder(
            controller: _ctrl,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              final item = items[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: GestureDetector(
                  onTap: () => widget.onTap?.call(item),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: _BannerCard(item: item),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(items.length, (i) {
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _page == i ? 18 : 6,
              height: 5,
              decoration: BoxDecoration(
                color: _page == i ? AppColors.primary : AppColors.chipInactive,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.item});
  final BannerItem item;

  @override
  Widget build(BuildContext context) {
    final banner = item.appBanner;
    if (banner != null) {
      if (banner.type == 'hype_triptych') {
        return _HypeTriptychCard(banner: banner);
      }
      return _StandardEditorialCard(banner: banner);
    }

    return _LegacyBannerImage(
      imageUrl: item.imageUrl,
      title: item.eventName,
    );
  }
}

class _StandardEditorialCard extends StatelessWidget {
  const _StandardEditorialCard({required this.banner});
  final dynamic banner;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = EventPoster.resolveUrl(banner.imageUrl as String?);
    final badge = banner.badge as String?;
    final title = banner.title as String? ?? '';
    final subtitle = banner.subtitle as String?;
    final ctaLabel = banner.ctaLabel as String?;

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        border: Border.all(color: AppColors.divider, width: 0.8),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (resolvedUrl != null)
            Image.network(
              resolvedUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _solidBackground(),
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : _solidBackground(),
            )
          else
            _solidBackground(),

          // Gradasi gelap dari kiri ke kanan agar teks terbaca tajam
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.black.withAlpha(225),
                  Colors.black.withAlpha(165),
                  Colors.black.withAlpha(70),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (badge != null && badge.isNotEmpty) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withAlpha(38),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      badge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleMedium.copyWith(
                    color: Colors.white,
                    fontSize: 15.5,
                    height: 1.2,
                  ),
                ),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: Colors.white.withAlpha(190),
                    ),
                  ),
                ],
                const Spacer(),
                if (ctaLabel != null && ctaLabel.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            ctaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.onPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 12,
                          color: AppColors.onPrimary,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _solidBackground() {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
      ),
    );
  }
}

class _HypeTriptychCard extends StatelessWidget {
  const _HypeTriptychCard({required this.banner});
  final dynamic banner;

  @override
  Widget build(BuildContext context) {
    final rawPosters = banner.posters as List<dynamic>? ?? const [];
    final badge = banner.badge as String?;
    final title = banner.title as String? ?? '';
    final subtitle = banner.subtitle as String?;
    final ctaLabel = banner.ctaLabel as String? ?? 'Lihat Semua Event';

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        border: Border.all(color: AppColors.divider, width: 0.8),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (badge != null && badge.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.urgent.withAlpha(42),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(
                          color: AppColors.urgent.withAlpha(115),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        badge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.urgent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium.copyWith(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white.withAlpha(185),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          ctaLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 13,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: _TriptychPosters(posters: rawPosters),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TriptychPosters extends StatelessWidget {
  const _TriptychPosters({required this.posters});
  final List<dynamic> posters;

  @override
  Widget build(BuildContext context) {
    final posterList = posters.take(3).toList();

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            _SingleMiniPoster(
              posterUrl: i < posterList.length ? posterList[i].posterUrl : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _SingleMiniPoster extends StatelessWidget {
  const _SingleMiniPoster({required this.posterUrl});
  final String? posterUrl;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = EventPoster.resolveUrl(posterUrl);

    return Container(
      width: 36,
      height: 54,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(120),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: Colors.white.withAlpha(30),
          width: 0.8,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: resolvedUrl != null
            ? Image.network(
                resolvedUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _fallbackIcon(),
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : _skeleton(),
              )
            : _fallbackIcon(),
      ),
    );
  }

  Widget _fallbackIcon() => Container(
        color: AppColors.surfaceHigh,
        child: const Center(
          child: Icon(
            Icons.confirmation_number_outlined,
            color: AppColors.primary,
            size: 16,
          ),
        ),
      );

  Widget _skeleton() => Container(color: AppColors.surfaceHigh);
}

class _LegacyBannerImage extends StatelessWidget {
  const _LegacyBannerImage({required this.imageUrl, required this.title});
  final String imageUrl;
  final String title;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = EventPoster.resolveUrl(imageUrl);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (resolvedUrl != null)
          Image.network(
            resolvedUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback(),
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : _skeleton(),
          )
        else
          _fallback(),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withAlpha(210),
              ],
            ),
          ),
        ),
        if (title.isNotEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium.copyWith(
                color: Colors.white,
                fontSize: 15,
              ),
            ),
          ),
      ],
    );
  }

  Widget _fallback() => Container(
        decoration: const BoxDecoration(gradient: AppColors.cardGradient),
        child: const Center(
          child: Icon(
            Icons.confirmation_number_outlined,
            color: AppColors.primary,
            size: 38,
          ),
        ),
      );

  Widget _skeleton() => Container(color: AppColors.surfaceHigh);
}
