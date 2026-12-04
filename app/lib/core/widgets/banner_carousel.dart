import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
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

/// Carousel banner full-width ramping (rasio ~5:2, tinggi 140px) bergaya TIX ID.
/// Menampilkan artwork gambar utuh tanpa overlay teks Flutter agar desain grafis
/// di dalam gambar tampil bersih, disertai indikator titik bulat di tengah bawah.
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
                  child: _BannerArtwork(item: item),
                ),
              );
            },
          ),
          if (items.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(items.length, (i) {
                    final active = _page == i;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3.5),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.textPrimary
                            : AppColors.textPrimary.withAlpha(105),
                        shape: BoxShape.circle,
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

class _BannerArtwork extends StatelessWidget {
  const _BannerArtwork({required this.item});
  final BannerItem item;

  @override
  Widget build(BuildContext context) {
    final banner = item.appBanner;
    String? rawUrl = item.imageUrl;

    if (banner != null) {
      final bannerUrl = banner.imageUrl as String?;
      if (bannerUrl != null && bannerUrl.isNotEmpty) {
        rawUrl = bannerUrl;
      } else if (banner.type == 'hype_triptych') {
        final rawPosters = banner.posters as List<dynamic>? ?? const [];
        return _TriptychFallbackArtwork(posters: rawPosters);
      }
    }

    final resolvedUrl = EventPoster.resolveUrl(rawUrl);
    if (resolvedUrl == null) {
      return _emptyArtwork();
    }

    return Image.network(
      resolvedUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => _emptyArtwork(),
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : _emptyArtwork(),
    );
  }

  Widget _emptyArtwork() {
    return const DecoratedBox(
      decoration: BoxDecoration(gradient: AppColors.cardGradient),
      child: Center(
        child: Icon(
          Icons.confirmation_number_outlined,
          color: AppColors.primary,
          size: 32,
        ),
      ),
    );
  }
}

/// Fallback visual murni tanpa teks apabila banner tipe triptych belum memiliki
/// gambar artwork khusus (`image_url` masih kosong).
class _TriptychFallbackArtwork extends StatelessWidget {
  const _TriptychFallbackArtwork({required this.posters});
  final List<dynamic> posters;

  @override
  Widget build(BuildContext context) {
    final posterList = posters.take(3).toList();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF143035),
            Color(0xFF0C1A1E),
          ],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                _MiniPoster(
                  posterUrl:
                      i < posterList.length ? posterList[i].posterUrl : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniPoster extends StatelessWidget {
  const _MiniPoster({required this.posterUrl});
  final String? posterUrl;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = EventPoster.resolveUrl(posterUrl);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xs),
      child: SizedBox(
        width: 58,
        height: 86,
        child: resolvedUrl != null
            ? Image.network(
                resolvedUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _fallback(),
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : _fallback(),
              )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() => Container(
        color: AppColors.surfaceHigh,
        child: const Center(
          child: Icon(
            Icons.confirmation_number_outlined,
            color: AppColors.primary,
            size: 18,
          ),
        ),
      );
}
