import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import 'badges.dart';
import 'event_poster.dart';

/// Model data untuk PosterCard dan ListingRow.
class ListingData {
  const ListingData({
    required this.id,
    required this.eventName,
    required this.venueName,
    required this.city,
    required this.eventDate,
    required this.pricePerTicket,
    required this.ticketCount,
    this.posterUrl,
    this.distanceKm,
    this.type,
    this.isSaved = false,
    this.discountPercent,
    this.status,
  });

  final String id;
  final String eventName;
  final String venueName;
  final String city;
  final DateTime eventDate;
  final int pricePerTicket;
  final int ticketCount;
  final String? posterUrl;
  final double? distanceKm;
  final TicketType? type;
  final bool isSaved;
  final int? discountPercent;
  final String? status;

  String get formattedPrice {
    final formatted = pricePerTicket.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
    return 'Rp $formatted';
  }

  String get distanceLabel {
    if (distanceKm == null) return '';
    return '${distanceKm!.toStringAsFixed(1).replaceAll('.', ',')} km';
  }
}

// ---------------------------------------------------------------------------
// PosterCard (carousel "Dekat Kamu")
// ---------------------------------------------------------------------------

class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.listing,
    this.onTap,
  });

  final ListingData listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Poster 2:3
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Stack(
                  children: [
                    _PosterImage(
                      posterUrl: listing.posterUrl,
                      eventName: listing.eventName,
                    ),
                    // Chip semi-transparan bawah
                    Positioned(
                      bottom: 8,
                      left: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(140), // 55%
                          borderRadius:
                              BorderRadius.circular(AppRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.confirmation_number_outlined,
                                color: AppColors.primary, size: 12),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${listing.ticketCount} tiket',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                    color: AppColors.primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              listing.eventName.toUpperCase(),
              style: AppTextStyles.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              [listing.venueName, listing.distanceLabel]
                  .where((s) => s.isNotEmpty)
                  .join(' · '),
              style:
                  AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              listing.formattedPrice,
              style: AppTextStyles.label,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// EventPosterCard (carousel "Acara Populer" bergaya PosterCard)
// ---------------------------------------------------------------------------

class EventPosterCard extends StatelessWidget {
  const EventPosterCard({
    super.key,
    required this.eventName,
    required this.subtitle,
    required this.ticketCount,
    this.minPrice,
    this.posterUrl,
    this.onTap,
  });

  final String eventName;
  final String subtitle;
  final int ticketCount;
  final int? minPrice;
  final String? posterUrl;
  final VoidCallback? onTap;

  String get _priceLabel {
    if (minPrice == null) return 'Belum ada tiket';
    final formatted = minPrice.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
    return 'Mulai Rp $formatted';
  }

  @override
  Widget build(BuildContext context) {
    final hasTickets = ticketCount > 0;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Poster 2:3
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Stack(
                  children: [
                    _PosterImage(
                      posterUrl: posterUrl,
                      eventName: eventName,
                    ),
                    // Chip semi-transparan bawah
                    Positioned(
                      bottom: 8,
                      left: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(140), // 55%
                          borderRadius:
                              BorderRadius.circular(AppRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              hasTickets
                                  ? Icons.confirmation_number_outlined
                                  : Icons.notifications_none_rounded,
                              color: AppColors.primary,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                hasTickets
                                    ? '$ticketCount tiket'
                                    : 'Pantau tiket',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                    color: AppColors.primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              eventName,
              style: AppTextStyles.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              _priceLabel,
              style: minPrice != null
                  ? AppTextStyles.label.copyWith(fontSize: 13)
                  : AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ListingRow (pencarian, kategori, Activity)
// ---------------------------------------------------------------------------

class ListingRow extends StatelessWidget {
  const ListingRow({
    super.key,
    required this.listing,
    this.onTap,
    this.onFavoriteTap,
    this.showStatusBadge = false,
  });

  final ListingData listing;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;
  final bool showStatusBadge;

  @override
  Widget build(BuildContext context) {
    final showBookmark = onFavoriteTap != null || listing.isSaved;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenH,
        vertical: 5,
      ),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, AppSpacing.lg, 8),
          decoration: BoxDecoration(
            gradient: AppColors.cardGradient,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Thumbnail konsentris 64x64 (20 - 8 = 12) serasi dengan Home
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: _PosterImage(
                    posterUrl: listing.posterUrl,
                    eventName: listing.eventName,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              // Info tengah
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.eventName,
                      style: AppTextStyles.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        listing.venueName,
                        listing.city,
                        if (listing.distanceKm != null) listing.distanceLabel,
                      ].join(' · '),
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: listing.type == TicketType.lastMinute
                                ? LastMinuteTimer(eventDate: listing.eventDate)
                                : CountdownBadge(
                                    eventDate: listing.eventDate,
                                    neutralIfNotUrgent: true,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Harga (aksen teal utama) + jumlah tiket + bookmark opsional
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (showStatusBadge && listing.status != null) ...[
                    ListingStatusBadge(status: listing.status!),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    listing.formattedPrice,
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${listing.ticketCount} tiket',
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary),
                      ),
                      if (showBookmark) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: onFavoriteTap,
                          behavior: HitTestBehavior.opaque,
                          child: Icon(
                            listing.isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_outline_rounded,
                            color: listing.isSaved
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            size: 18,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared poster image widget
// ---------------------------------------------------------------------------

class _PosterImage extends StatelessWidget {
  const _PosterImage({this.posterUrl, required this.eventName});

  final String? posterUrl;
  final String eventName;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = EventPoster.resolveUrl(posterUrl);
    if (resolvedUrl == null) return _fallback();
    return Image.network(
      resolvedUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallback(),
      loadingBuilder: (_, child, prog) =>
          prog == null ? child : _skeleton(),
    );
  }

  Widget _fallback() => Container(
        color: AppColors.surfaceHigh,
        child: const Center(
          child: Icon(Icons.confirmation_number_outlined,
              color: AppColors.primary, size: 24),
        ),
      );

  Widget _skeleton() => Container(color: AppColors.surfaceHigh);
}

