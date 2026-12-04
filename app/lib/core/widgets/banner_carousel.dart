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

/// Carousel banner full-bleed (edge-to-edge tanpa border) dengan tipografi
/// editorial minimalis yang serasi dengan palet gelap Biru-Teal Droptix.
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
        height: 184,
        child: EmptyState(
          icon: Icons.image_not_supported_outlined,
          message: 'Tidak ada banner tersedia.',
        ),
      );
    }

    return SizedBox(
      height: 186,
      child: Stack(
        children: [
          PageView.builder(
            controller: _ctrl,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              final item = items[i];
              return GestureDetector(
                onTap: () => widget.onTap?.call(item),
                behavior: HitTestBehavior.opaque,
                child: _BannerCard(item: item),
              );
            },
          ),
          // Indikator titik minimalis di kanan bawah banner
          if (items.length > 1)
            Positioned(
              right: AppSpacing.screenH,
              bottom: 14,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(items.length, (i) {
                  final active = _page == i;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.only(left: 4),
                    width: active ? 16 : 5,
                    height: 4,
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primary
                          : AppColors.textPrimary.withAlpha(90),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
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

    return Stack(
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

        // Scrim halus dari bawah & kiri agar tipografi terbaca bersih tanpa kotak tombol
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.35, 1.0],
              colors: [
                AppColors.bg.withAlpha(45),
                Colors.black.withAlpha(110),
                AppColors.bg.withAlpha(242),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              stops: const [0.0, 0.72, 1.0],
              colors: [
                AppColors.bg.withAlpha(165),
                Colors.transparent,
                Colors.transparent,
              ],
            ),
          ),
        ),

        // Tipografi editorial minimalis di kiri bawah
        Positioned(
          left: AppSpacing.screenH,
          right: 76,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (badge != null && badge.isNotEmpty) ...[
                Text(
                  badge.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 5),
              ],
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  letterSpacing: -0.4,
                ),
              ),
              if (subtitle != null && subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 12,
                    color: AppColors.textPrimary.withAlpha(185),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _solidBackground() {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF132A2E),
            AppColors.bg,
          ],
        ),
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

    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF13292D),
                Color(0xFF0C181C),
                AppColors.bg,
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  18,
                  10,
                  22,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (badge != null && badge.isNotEmpty) ...[
                      Text(
                        badge.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 12,
                          color: AppColors.textPrimary.withAlpha(185),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.screenH, bottom: 10),
                child: Center(
                  child: _TriptychPosters(posters: rawPosters),
                ),
              ),
            ),
          ],
        ),
      ],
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
            if (i > 0) const SizedBox(width: 6),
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

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xs),
      child: SizedBox(
        width: 42,
        height: 62,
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
                AppColors.bg.withAlpha(235),
              ],
            ),
          ),
        ),
        if (title.isNotEmpty)
          Positioned(
            left: AppSpacing.screenH,
            right: 76,
            bottom: 16,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium.copyWith(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                height: 1.2,
                letterSpacing: -0.4,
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
