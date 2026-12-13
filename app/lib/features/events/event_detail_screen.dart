import 'package:flutter/material.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/auth/token_storage.dart';
import '../../core/location/location_controller.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/event_poster.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/user_avatar.dart';
import '../listings/listing_detail_screen.dart';
import '../listings/listing_models.dart';
import '../sell/sell_screen.dart';
import 'event_models.dart';
import 'event_repository.dart';

/// Halaman Khusus Event (Event Hub ala TicketSwap) di Droptix.
/// Mengumpulkan seluruh tiket yang dijual oleh berbagai penjual untuk satu event,
/// dilengkapi filter urutan, pemantauan notifikasi tiket baru (Ticket Alert),
/// serta tombol jual tiket acara ini.
class EventDetailScreen extends StatefulWidget {
  const EventDetailScreen({
    super.key,
    required this.eventId,
    this.initialEvent,
    this.eventRepository,
  });

  final int eventId;
  final EventItem? initialEvent;
  final EventRepository? eventRepository;

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  late EventRepository _eventRepo;
  bool _repoInitialized = false;
  late final ScrollController _scrollController;
  late final ValueNotifier<double> _scrollOffsetNotifier;

  EventDetailModel? _detail;
  bool _isLoading = true;
  String? _errorMessage;

  String _selectedSort = 'termurah'; // 'termurah' | 'terdekat' | 'segera' | 'terbaru'
  bool _isTogglingAlert = false;

  static const _sortOptions = [
    {'key': 'termurah', 'label': 'Termurah'},
    {'key': 'terdekat', 'label': 'Terdekat'},
    {'key': 'segera', 'label': 'Segera Tayang'},
    {'key': 'terbaru', 'label': 'Terbaru'},
  ];

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollOffsetNotifier = ValueNotifier<double>(0.0);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollOffsetNotifier.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final clamped = _scrollController.offset.clamp(0.0, 200.0);
      if ((clamped - _scrollOffsetNotifier.value).abs() >= 1.0 ||
          (clamped == 0.0 && _scrollOffsetNotifier.value != 0.0)) {
        _scrollOffsetNotifier.value = clamped;
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_repoInitialized) {
      final client = AuthScope.maybeOf(context)?.repository.client ??
          ApiClient(tokenStorage: TokenStorage());
      _eventRepo = widget.eventRepository ?? EventRepository(client);
      _repoInitialized = true;
      _fetchEventDetail();
    }
  }

  Future<void> _fetchEventDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final location = LocationScope.maybeOf(context);
      final detail = await _eventRepo.getEventDetail(
        widget.eventId,
        sort: _selectedSort,
        lat: location?.lat,
        lng: location?.lng,
      );

      if (mounted) {
        setState(() {
          _detail = detail;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Gagal memuat informasi event: ${e.toString()}';
        });
      }
    }
  }

  Future<void> _toggleAlert() async {
    final detail = _detail;
    if (detail == null || _isTogglingAlert) return;

    final auth = AuthScope.of(context);
    auth.requireAuthAction(context, () async {
      setState(() => _isTogglingAlert = true);
      try {
        final nextActive = await _eventRepo.toggleEventAlert(widget.eventId);
        if (mounted) {
          setState(() {
            _detail = _detail?.copyWith(isAlertActive: nextActive);
            _isTogglingAlert = false;
          });

          final message = nextActive
              ? 'Notifikasi diaktifkan. Anda akan diberitahu saat ada tiket baru.'
              : 'Notifikasi tiket untuk event ini dimatikan.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: AppColors.surfaceHigh,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isTogglingAlert = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal memperbarui notifikasi: $e'),
              backgroundColor: AppColors.urgent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    });
  }

  void _onSortChanged(String sortKey) {
    if (_selectedSort == sortKey) return;
    setState(() {
      _selectedSort = sortKey;
    });
    _fetchEventDetail();
  }

  void _goToSell() {
    final detail = _detail;
    final event = detail?.event ?? widget.initialEvent;
    if (event == null) return;

    final auth = AuthScope.of(context);
    auth.requireAuthAction(context, () {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SellScreen(initialEvent: event),
        ),
      );
    });
  }

  String _formatPrice(int harga) {
    final s = harga.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
    return 'Rp $s';
  }

  String _formatDate(DateTime dt) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    final d = days[dt.weekday - 1];
    final m = months[dt.month - 1];
    final hour = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d, ${dt.day} $m · $hour:$min';
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final titleText =
        _detail?.event.nama ?? widget.initialEvent?.nama ?? 'Detail Event';

    return ValueListenableBuilder<double>(
      valueListenable: _scrollOffsetNotifier,
      builder: (context, scrollOffset, bodyChild) {
        final glowOpacity = (1.0 - (scrollOffset / 160.0)).clamp(0.0, 1.0);
        final headerProgress = (scrollOffset / 36.0).clamp(0.0, 1.0);

        return AppBackground(
          glowOpacity: glowOpacity,
          child: Scaffold(
            extendBodyBehindAppBar: true,
            backgroundColor: Colors.transparent,
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: Container(
                decoration: BoxDecoration(
                  color:
                      AppColors.bg.withAlpha((headerProgress * 255).round()),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white
                          .withAlpha((headerProgress * 18).round()),
                      width: 1,
                    ),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: 56,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: AppSpacing.screenH - AppSpacing.md,
                        right: AppSpacing.screenH,
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.of(context).maybePop(),
                            behavior: HitTestBehavior.opaque,
                            child: const SizedBox(
                              width: AppTouchTarget.min,
                              height: AppTouchTarget.min,
                              child: Center(
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  color: AppColors.textPrimary,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              titleText,
                              style: AppTextStyles.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            body: bodyChild,
          ),
        );
      },
      child: _buildBody(topInset + 56),
    );
  }

  Widget _buildBody(double topPadding) {
    if (_isLoading && _detail == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_errorMessage != null && _detail == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenH),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.urgent, size: 48),
              const SizedBox(height: AppSpacing.md),
              Text('Terjadi Kendala', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Coba Lagi',
                onPressed: _fetchEventDetail,
              ),
            ],
          ),
        ),
      );
    }

    final detail = _detail!;
    final event = detail.event;
    final stats = detail.stats;

    return RefreshIndicator(
      edgeOffset: topPadding,
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceHigh,
      onRefresh: _fetchEventDetail,
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          topPadding + AppSpacing.sm,
          AppSpacing.screenH,
          AppSpacing.xxl,
        ),
        children: [
          // 1. Header Ringkasan Event (Poster + Info)
          _buildEventHeader(event),
          const SizedBox(height: AppSpacing.md),

          // 2. Kotak Statistik (Penjual Aktif · Tiket Tersedia · Harga Mulai)
          _buildStatsCard(stats),
          const SizedBox(height: AppSpacing.md),

          // 3. Action Bar: Pantau Event & Jual Tiket Ini
          _buildActionBar(detail),
          const SizedBox(height: AppSpacing.xl),

          // 4. Section Baris Urutan (Filter Bar)
          _buildFilterBar(detail),
          const SizedBox(height: AppSpacing.md),

          // 5. Daftar Tiket Yang Dijual
          if (detail.listings.isEmpty)
            _buildEmptyListings()
          else
            ...detail.listings.map((l) => _buildListingCard(l)),
        ],
      ),
    );
  }

  Widget _buildEventHeader(EventItem event) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Poster 2:3 konsentris (20 - 8 ≈ 12)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox(
              width: 86,
              height: 129,
              child: EventPoster(
                title: event.nama,
                posterUrl: event.posterUrl,
                categorySlug: event.category.slug,
                width: 86,
                borderRadius: AppRadius.sm,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),

          // Detail Teks Event
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withAlpha(28),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      event.category.nama,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  Text(
                    event.nama,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          event.venue != null
                              ? '${event.venue!.nama}, ${event.venue!.kota}'
                              : (event.category.slug == 'bioskop'
                                  ? 'Bioskop Multi-Lokasi'
                                  : 'Indonesia'),
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),

                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined,
                          size: 13, color: AppColors.textSecondary),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          event.tanggal != null
                              ? _formatDate(event.tanggal!)
                              : (event.tanggalOpsi.isNotEmpty
                                  ? '${event.tanggalOpsi.length} Jadwal Penayangan'
                                  : 'Segera Hadir'),
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard(EventStatsModel stats) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // 1. Penjual Aktif (kiri)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${stats.sellersCount}',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Penjual Aktif',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const VerticalDivider(
              color: AppColors.hairline,
              width: 1,
              thickness: 1,
              indent: 4,
              endIndent: 4,
            ),

            // 2. Tiket Tersedia (tengah)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${stats.availableTicketsCount}',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tiket Tersedia',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const VerticalDivider(
              color: AppColors.hairline,
              width: 1,
              thickness: 1,
              indent: 4,
              endIndent: 4,
            ),

            // 3. Harga Mulai (kanan — fokus aksen Biru-Teal)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    stats.minPrice != null
                        ? _formatPrice(stats.minPrice!)
                        : '-',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Harga Mulai',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionBar(EventDetailModel detail) {
    final isAlert = detail.isAlertActive;

    return Row(
      children: [
        // Tombol Pantau / Ticket Alert
        Expanded(
          child: SizedBox(
            height: AppTouchTarget.min,
            child: OutlinedButton.icon(
              onPressed: _isTogglingAlert ? null : _toggleAlert,
              icon: Icon(
                isAlert
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 18,
                color: isAlert ? AppColors.primary : AppColors.textPrimary,
              ),
              label: Text(
                isAlert ? 'Dipantau' : 'Pantau Tiket',
                style: AppTextStyles.label.copyWith(
                  color: isAlert ? AppColors.primary : AppColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color: isAlert
                      ? AppColors.primary.withAlpha(150)
                      : AppColors.hairline,
                  width: 1,
                ),
                backgroundColor: isAlert
                    ? AppColors.primary.withAlpha(28)
                    : AppColors.surfaceHigh,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),

        // Tombol Jual Tiket Acara Ini
        Expanded(
          child: SizedBox(
            height: AppTouchTarget.min,
            child: ElevatedButton.icon(
              onPressed: _goToSell,
              icon: const Icon(Icons.add_circle_outline_rounded,
                  size: 18, color: AppColors.onPrimary),
              label: Text(
                'Jual Tiket',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterBar(EventDetailModel detail) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Tiket Tersedia (${detail.listings.length})',
                style: AppTextStyles.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_isLoading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Chips urutan — seragam 100% dengan FilterChipRow di SearchScreen
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _sortOptions.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, idx) {
              final opt = _sortOptions[idx];
              final isSelected = _selectedSort == opt['key'];
              return GestureDetector(
                onTap: () => _onSortChanged(opt['key']!),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary.withAlpha(32)
                        : AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary.withAlpha(140)
                          : AppColors.hairline,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    opt['label']!,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 12.5,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary.withAlpha(220),
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildListingCard(ListingItem listing) {
    final sellerHandle = listing.seller?.username != null &&
            listing.seller!.username!.isNotEmpty
        ? '@${listing.seller!.username}'
        : (listing.seller?.nama ?? 'Penjual');
    final sellerDisplayName = listing.seller?.nama ?? sellerHandle;
    final isLimited = listing.jenis == 'limited';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ListingDetailScreen(
                listingId: listing.id,
                initialItem: listing,
              ),
            ),
          );
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: AppColors.cardGradient,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Baris Atas: Waktu / Timer Last-Minute & Tag Jenis Halus
              Row(
                children: [
                  if (!isLimited)
                    Expanded(
                      child: LastMinuteTimer(eventDate: listing.waktuAcara),
                    )
                  else ...[
                    const Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _formatDate(listing.waktuAcara),
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: isLimited
                          ? AppColors.primary.withAlpha(24)
                          : AppColors.urgent.withAlpha(26),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      isLimited ? 'Limited' : 'Last-Minute',
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isLimited ? AppColors.primary : AppColors.urgent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Baris Venue & Jarak Netral
              Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${listing.venueNama}, ${listing.kota}',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (listing.jarakKm != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${listing.jarakKm} km',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),

              // Seksi / Kursi
              if (listing.seksi != null || listing.noKursi != null) ...[
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(Icons.event_seat_outlined,
                        size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        [
                          if (listing.seksi != null) listing.seksi!,
                          if (listing.noKursi != null)
                            'Kursi ${listing.noKursi!}',
                        ].join(' · '),
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: AppColors.hairline, height: 1),
              ),

              // Baris Bawah: Profil Penjual (Avatar + @username + stok) & Harga Teal
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  UserAvatar(
                    fotoUrl: listing.seller?.fotoUrl,
                    nama: sellerDisplayName,
                    radius: 16,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sellerHandle,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Sisa ${listing.jumlahTersedia} tiket',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Harga & Diskon (fokus aksen Biru-Teal)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (listing.hargaAsli != null &&
                          listing.hargaAsli! > listing.harga) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatPrice(listing.hargaAsli!),
                              style: AppTextStyles.caption.copyWith(
                                decoration: TextDecoration.lineThrough,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (listing.diskonPersen != null) ...[
                              const SizedBox(width: 4),
                              DiscountBadge(percent: listing.diskonPersen!),
                            ],
                          ],
                        ),
                      ],
                      Text(
                        _formatPrice(listing.harga),
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  Widget _buildEmptyListings() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.confirmation_number_outlined,
            size: 48,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Belum Ada Tiket yang Dijual',
            style: AppTextStyles.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Belum ada pengguna yang menjual tiket untuk acara ini. '
            'Aktifkan notifikasi untuk mendapat info saat tiket masuk, '
            'atau jadilah yang pertama menjual tiketmu di sini!',
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Jual Tiket Acara Ini',
            icon: Icons.add_rounded,
            onPressed: _goToSell,
          ),
        ],
      ),
    );
  }
}
