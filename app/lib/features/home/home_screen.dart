import 'package:flutter/material.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/auth/token_storage.dart';
import '../../core/location/location_controller.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../chat/chat_socket_service.dart';
import '../events/event_detail_screen.dart';
import '../events/event_models.dart';
import '../events/event_repository.dart';
import '../listings/listing_detail_screen.dart';
import '../listings/listing_models.dart';
import '../listings/listing_repository.dart';
import '../location/location_picker_sheet.dart';
import '../notifications/notification_repository.dart';
import '../notifications/notifications_screen.dart';
import '../search/search_screen.dart';

/// Halaman Home Droptix bergaya editorial minimalis dark mode.
/// Struktur:
/// 1. AppHeader (wordmark Droptix, pil lokasi ramping, lonceng notifikasi)
/// 2. SearchBar ramping
/// 3. Kartu sorotan ringkas "Segera Berakhir" (jika ada tiket < 24 jam)
/// 4. Baris chip kategori & jenis resell (1 baris horizontal bersih)
/// 5. Section utama "Acara Populer" (kartu event besar dengan poster + "Lihat tiket ->")
/// 6. Section "Tiket Terbaru" (daftar kartu lembut, pagination scroll tanpa batas)
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.listingRepository,
    this.eventRepository,
    this.notificationRepository,
    this.socketService,
    this.onNavigateToTab,
    this.onListingTap,
    this.onSearchTap,
    this.onCategoryTap,
    this.onDateFilterTap,
    this.onResellTypeTap,
  });

  final ListingRepository? listingRepository;
  final EventRepository? eventRepository;
  final NotificationRepository? notificationRepository;
  final ChatSocketService? socketService;
  final void Function(int tabIndex)? onNavigateToTab;
  final void Function(ListingItem item)? onListingTap;
  final void Function(String query)? onSearchTap;
  final void Function(String categorySlug, String categoryName)? onCategoryTap;
  final void Function(String dateFilter)? onDateFilterTap;
  final void Function(String resellType)? onResellTypeTap;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ListingRepository _listingRepo;
  late final EventRepository _eventRepo;
  late final ScrollController _scrollController;
  late final ValueNotifier<double> _scrollOffsetNotifier;

  String _city = 'Surabaya';
  double? _lat;
  double? _lng;

  // 0. Slide Banner dari GET /api/v1/banners (sinkron dengan Dashboard Admin)
  // dengan fallback foto editorial bawaan bila server belum merespons.
  static const List<BannerItem> _fallbackBanners = [
    BannerItem(
      imageUrl: 'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?w=1200&q=80',
      eventName: 'Tiket Konser Resell',
      subtitle: 'Cari tiket sold-out tangan kedua',
      targetAction: 'limited',
    ),
    BannerItem(
      imageUrl: 'https://images.unsplash.com/photo-1459749411175-04bf5292ceea?w=1200&q=80',
      eventName: 'Acara Paling Ramai',
      subtitle: 'Pantau acara populer minggu ini',
      targetAction: 'search',
    ),
    BannerItem(
      imageUrl: 'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?w=1200&q=80',
      eventName: 'Jual Tiket Cepat',
      subtitle: 'Batal nonton? Jual langsung di sini',
      targetAction: 'sell',
    ),
    BannerItem(
      imageUrl: 'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=1200&q=80',
      eventName: 'Tiket Menit Terakhir',
      subtitle: 'Harga miring acara segera mulai',
      targetAction: 'last_minute',
    ),
  ];

  List<BannerItem> _banners = _fallbackBanners;

  // 1. Acara Populer (Carousel kartu foto full-bleed)
  List<PopularEventItem> _popularEvents = [];
  bool _isLoadingPopular = true;
  String? _popularError;

  // 2. Segera Berakhir (Compact Upcoming Card)
  List<ListingItem> _endingSoonListings = [];
  bool _isLoadingEndingSoon = true;

  // 3. Tiket Terbaru (Pagination)
  final List<ListingItem> _recentListings = [];
  int _recentPage = 1;
  static const int _recentLimit = 20;
  int _recentTotal = 0;
  bool _isLoadingRecentInitial = true;
  bool _isLoadingRecentMore = false;
  String? _recentError;

  bool _isFirstDependencyCheck = true;

  @override
  void initState() {
    super.initState();
    final apiClient = ApiClient(tokenStorage: TokenStorage());
    _listingRepo = widget.listingRepository ?? ListingRepository(apiClient);
    _eventRepo = widget.eventRepository ?? EventRepository(apiClient);

    _scrollController = ScrollController();
    _scrollOffsetNotifier = ValueNotifier<double>(0.0);
    _scrollController.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final loc = LocationScope.maybeOf(context);
    if (loc != null) {
      final locCity = loc.city;
      final locLat = loc.lat;
      final locLng = loc.lng;

      if (_isFirstDependencyCheck) {
        _isFirstDependencyCheck = false;
        _city = locCity;
        _lat = locLat;
        _lng = locLng;
        _fetchHomeData();
      } else if (_city != locCity || _lat != locLat || _lng != locLng) {
        _city = locCity;
        _lat = locLat;
        _lng = locLng;
        _fetchHomeData();
      }
    } else if (_isFirstDependencyCheck) {
      _isFirstDependencyCheck = false;
      _fetchHomeData();
    }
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
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 250 &&
        !_isLoadingRecentMore &&
        !_isLoadingRecentInitial &&
        _recentListings.length < _recentTotal) {
      _loadMoreRecent();
    }
  }

  Future<void> _fetchHomeData() async {
    await Future.wait([
      _loadBanners(),
      _loadPopularEvents(),
      _loadEndingSoonListings(),
      _loadRecentListings(refresh: true),
    ]);
  }

  Future<void> _loadBanners() async {
    try {
      final appBanners = await _eventRepo.getBanners();
      if (mounted && appBanners.isNotEmpty) {
        setState(() {
          _banners = appBanners.map((b) => b.toBannerItem()).toList();
        });
      }
    } catch (_) {
      // Tetap gunakan _fallbackBanners agar Home selalu rapi
    }
  }

  Future<void> _loadPopularEvents() async {
    setState(() {
      _isLoadingPopular = true;
      _popularError = null;
    });
    try {
      final list = await _eventRepo.getPopularEvents();
      if (mounted) {
        setState(() {
          _popularEvents = list;
          _isLoadingPopular = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _popularEvents = [];
          _popularError = e.toString();
          _isLoadingPopular = false;
        });
      }
    }
  }

  Future<void> _loadEndingSoonListings() async {
    setState(() {
      _isLoadingEndingSoon = true;
    });
    try {
      final result = await _listingRepo.getListings(
        dalamJam: 24,
        sort: 'segera',
        limit: 5,
        tersedia: true,
      );
      if (mounted) {
        setState(() {
          _endingSoonListings = result.items;
          _isLoadingEndingSoon = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _endingSoonListings = [];
          _isLoadingEndingSoon = false;
        });
      }
    }
  }

  Future<void> _loadRecentListings({required bool refresh}) async {
    if (refresh) {
      setState(() {
        _isLoadingRecentInitial = true;
        _recentError = null;
        _recentPage = 1;
      });
    } else {
      setState(() {
        _isLoadingRecentMore = true;
      });
    }

    try {
      final targetPage = refresh ? 1 : _recentPage + 1;
      final result = await _listingRepo.getListings(
        sort: 'terbaru',
        page: targetPage,
        limit: _recentLimit,
        tersedia: true,
      );

      if (mounted) {
        setState(() {
          if (refresh) {
            _recentListings.clear();
          }
          _recentListings.addAll(result.items);
          _recentTotal = result.total;
          _recentPage = targetPage;
          _isLoadingRecentInitial = false;
          _isLoadingRecentMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingRecentInitial = false;
          _isLoadingRecentMore = false;
          _recentError = e.toString();
        });
      }
    }
  }

  void _loadMoreRecent() {
    _loadRecentListings(refresh: false);
  }

  // --- Navigasi ---

  void _openSearch({
    String? query,
    String? categorySlug,
    String? categoryName,
    String? jenis,
    String? tanggal,
    String? sort,
    int? maxKm,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          listingRepository: _listingRepo,
          eventRepository: _eventRepo,
          initialQuery: query,
          categorySlug: categorySlug,
          categoryName: categoryName,
          initialJenis: jenis,
          initialTanggal: tanggal,
          initialSort: sort,
          userLat: _lat,
          userLng: _lng,
          initialMaxKm: maxKm,
          onListingTap: widget.onListingTap ?? _handleListingTap,
          onSellPressed: () {
            Navigator.of(context).pop();
            widget.onNavigateToTab?.call(2);
          },
        ),
      ),
    );
  }

  void _handleListingTap(ListingItem item) {
    if (widget.onListingTap != null) {
      widget.onListingTap!(item);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListingDetailScreen(
            listingId: item.id,
            initialItem: item,
            listingRepository: _listingRepo,
          ),
        ),
      );
    }
  }

  void _openEventDetail(EventItem event) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventDetailScreen(
          eventId: event.id,
          initialEvent: event,
          eventRepository: _eventRepo,
        ),
      ),
    );
  }

  void _openNotifications() {
    final auth = AuthScope.maybeOf(context);
    void navigate() {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NotificationsScreen(
            notificationRepository: widget.notificationRepository,
            socketService: widget.socketService,
          ),
        ),
      );
    }

    if (auth != null) {
      auth.requireAuthAction(context, navigate);
    } else {
      navigate();
    }
  }

  String _formatPrice(int harga) {
    final s = harga.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
    return 'Rp $s';
  }

  String _formatEventDate(EventItem event) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    if (event.tanggal != null) {
      final dt = event.tanggal!.toLocal();
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
    }
    if (event.tanggalOpsi.isNotEmpty) {
      final parsed = DateTime.tryParse(event.tanggalOpsi.first);
      if (parsed != null) {
        return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
      }
    }
    return '';
  }

  // --- Sub-widgets ---

  /// Search bar ramping menyatu dengan background.
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: GestureDetector(
        onTap: () => _openSearch(),
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: AppTouchTarget.min,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          decoration: BoxDecoration(
            gradient: AppColors.cardGradient,
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Cari acara, artis, bioskop…',
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Slide banner minimalis 2 baris (tersinkron dengan Dashboard Admin /api/v1/banners).
  Widget _buildBanners() {
    return BannerCarousel(
      items: _banners,
      onTap: (item) {
        final banner = item.appBanner;
        if (banner is AppBanner) {
          switch (banner.targetType) {
            case 'sell':
              widget.onNavigateToTab?.call(2);
              return;
            case 'event':
              final eventId = int.tryParse(banner.targetPayload ?? '');
              if (eventId != null) {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EventDetailScreen(
                      eventId: eventId,
                      eventRepository: _eventRepo,
                    ),
                  ),
                );
                return;
              }
              break;
            case 'category':
              final catSlug = banner.targetPayload ?? '';
              if (widget.onCategoryTap != null) {
                widget.onCategoryTap!(catSlug, banner.title);
              } else {
                _openSearch(categorySlug: catSlug, categoryName: banner.title);
              }
              return;
            case 'filter':
              final payload = banner.targetPayload ?? 'last_minute';
              if (widget.onResellTypeTap != null) {
                widget.onResellTypeTap!(payload);
              } else {
                _openSearch(jenis: payload);
              }
              return;
            case 'search':
            default:
              if (banner.targetPayload == 'trending') {
                _openSearch(sort: 'tren');
              } else {
                final q = banner.targetPayload ?? banner.title;
                if (widget.onSearchTap != null) {
                  widget.onSearchTap!(q);
                } else {
                  _openSearch(query: q);
                }
              }
              return;
          }
        }
        switch (item.targetAction) {
          case 'limited':
            if (widget.onResellTypeTap != null) {
              widget.onResellTypeTap!('limited');
            } else {
              _openSearch(jenis: 'limited');
            }
            return;
          case 'last_minute':
            if (widget.onResellTypeTap != null) {
              widget.onResellTypeTap!('last_minute');
            } else {
              _openSearch(jenis: 'last_minute');
            }
            return;
          case 'sell':
            widget.onNavigateToTab?.call(2);
            return;
          case 'search':
          default:
            _openSearch();
            return;
        }
      },
    );
  }

  /// Section "Segera Berakhir": tiket yang acaranya dimulai dalam 24 jam.
  /// Hanya tampil bila ada datanya. Memakai kartu tiket yang sama dengan
  /// "Tiket Terbaru" agar keduanya terbaca sebagai satu keluarga komponen.
  Widget _buildEndingSoonSection() {
    if (_isLoadingEndingSoon || _endingSoonListings.isEmpty) {
      return const SizedBox.shrink();
    }
    final items = _endingSoonListings.take(2).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        SectionHeader(
          title: 'Segera Berakhir',
          onSeeAll: () => _openSearch(sort: 'segera'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                _buildRecentTicketCard(items[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Baris 5 kategori lingkaran bulat (Konser, Bioskop, Olahraga, Voucher, Lainnya).
  Widget _buildQuickFilterBar() {
    const categoriesWithSlugs = [
      ('Konser', 'konser-festival', Icons.music_note_rounded),
      ('Bioskop', 'bioskop', Icons.movie_rounded),
      ('Olahraga', 'olahraga', Icons.sports_soccer_rounded),
      ('Voucher', 'voucher', Icons.local_offer_rounded),
      ('Lainnya', 'hiburan-lain', Icons.more_horiz_rounded),
    ];

    final items = categoriesWithSlugs
        .map((cat) => CategoryItem(
              label: cat.$1,
              icon: cat.$3,
              onTap: () {
                if (widget.onCategoryTap != null) {
                  widget.onCategoryTap!(cat.$2, cat.$1);
                } else {
                  _openSearch(categorySlug: cat.$2, categoryName: cat.$1);
                }
              },
            ))
        .toList();

    return CategoryRow(categories: items);
  }

  Widget _buildResellTypeTiles() {
    return ResellTypeTiles(
      onLimitedTap: () {
        if (widget.onResellTypeTap != null) {
          widget.onResellTypeTap!('limited');
        } else {
          _openSearch(jenis: 'limited');
        }
      },
      onLastMinuteTap: () {
        if (widget.onResellTypeTap != null) {
          widget.onResellTypeTap!('last_minute');
        } else {
          _openSearch(jenis: 'last_minute');
        }
      },
    );
  }

  /// Section utama "Acara Populer" bergaya carousel kartu foto full-bleed
  /// (dengan kartu berikutnya mengintip di kanan dan teks minimalis di bawah).
  Widget _buildPopularEventsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Sedang Populer',
          onSeeAll: () => _openSearch(),
        ),
        if (_isLoadingPopular)
          SizedBox(
            height: 282,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenH,
              ),
              itemCount: 2,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, _) => Container(
                width: 188,
                height: 282,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
          )
        else if (_popularError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: Text(
              'Gagal memuat acara populer.',
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary),
            ),
          )
        else if (_popularEvents.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                'Belum ada acara populer saat ini.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
          )
        else
          SizedBox(
            height: 302,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              // Ruang atas/bawah agar bayangan poster tidak terpotong.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.xs,
                AppSpacing.screenH,
                16,
              ),
              itemCount: _popularEvents.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, index) {
                return SizedBox(
                  width: 188,
                  height: 282,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      boxShadow: AppElevation.floating,
                    ),
                    child: _buildFeaturedEventCard(_popularEvents[index]),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildFeaturedEventCard(PopularEventItem item) {
    final event = item.event;
    final resolvedPoster = EventPoster.resolveUrl(event.posterUrl);
    final dateText = _formatEventDate(event);
    final overline = [
      if (dateText.isNotEmpty) dateText else event.category.nama,
      if (item.minPrice != null) 'Mulai ${_formatPrice(item.minPrice!)}',
    ].join(' · ');

    final hasTickets = item.availableTicketsCount > 0;

    return GestureDetector(
      onTap: () => _openEventDetail(event),
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (resolvedPoster != null)
              Image.network(
                resolvedPoster,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _cardImageFallback(event),
              )
            else
              _cardImageFallback(event),

            // Gradasi gelap lembut dari bawah ke atas
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.38, 0.72, 1.0],
                  colors: [
                    AppColors.bg.withAlpha(15),
                    AppColors.bg.withAlpha(45),
                    AppColors.bg.withAlpha(205),
                    AppColors.bg.withAlpha(250),
                  ],
                ),
              ),
            ),

            // Hairline tipis di tepi poster
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.hairline),
              ),
            ),

            // Pill jumlah tiket di pojok kanan atas
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.bg.withAlpha(165),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text(
                  hasTickets ? '${item.availableTicketsCount} tiket' : 'Pantau',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            // Teks minimalis di pojok kiri bawah (gaya referensi)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    overline,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textPrimary.withAlpha(210),
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    event.nama,
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                    maxLines: 2,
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

  /// Section "Tiket Terbaru" dengan kartu-kartu lembut seperti "Events Nearby You" di referensi.
  Widget _buildRecentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Tiket Terbaru',
          onSeeAll: () => _openSearch(sort: 'terbaru'),
        ),
        if (_isLoadingRecentInitial)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: LoadingState(itemCount: 3),
          )
        else if (_recentError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: Text(
              'Gagal memuat tiket terbaru.',
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary),
            ),
          )
        else if (_recentListings.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                'Belum ada tiket yang baru ditambahkan.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
          )
        else
          ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            padding:
                const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            itemCount: _recentListings.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) {
              final item = _recentListings[index];
              return _buildRecentTicketCard(item);
            },
          ),
        if (_isLoadingRecentMore)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRecentTicketCard(ListingItem item) {
    final resolvedPoster = EventPoster.resolveUrl(item.event.posterUrl);
    return GestureDetector(
      onTap: () => _handleListingTap(item),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, AppSpacing.lg, 8),
        decoration: BoxDecoration(
          gradient: AppColors.cardGradient,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          children: [
            ClipRRect(
              // Konsentris: 20 (kartu) - 8 (padding) = 12
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: SizedBox(
                width: 64,
                height: 64,
                child: resolvedPoster != null
                    ? Image.network(
                        resolvedPoster,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _miniFallback(),
                      )
                    : _miniFallback(),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.event.nama,
                    style: AppTextStyles.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.venueNama} · ${item.kota}',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: item.jenis == 'last_minute'
                              ? LastMinuteTimer(eventDate: item.waktuAcara)
                              : CountdownBadge(
                                  eventDate: item.waktuAcara,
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
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatPrice(item.harga),
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.jumlahTersedia} tiket',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniFallback() {
    return Container(
      color: AppColors.surfaceHigh,
      child: const Center(
        child: Icon(
          Icons.confirmation_number_outlined,
          color: AppColors.primary,
          size: 20,
        ),
      ),
    );
  }

  Widget _cardImageFallback(EventItem event) {
    return Container(
      color: AppColors.surfaceHigh,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.confirmation_number_outlined,
              color: AppColors.primary,
              size: 32,
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                event.nama,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadNotifier = widget.socketService?.unreadNotificationsNotifier;
    final topInset = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<double>(
      valueListenable: _scrollOffsetNotifier,
      builder: (context, scrollOffset, child) {
        final glowOpacity = (1.0 - (scrollOffset / 160.0)).clamp(0.0, 1.0);
        final headerProgress = (scrollOffset / 36.0).clamp(0.0, 1.0);
        return AppBackground(
          glowOpacity: glowOpacity,
          child: Scaffold(
            extendBodyBehindAppBar: true,
            backgroundColor: Colors.transparent,
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: unreadNotifier != null
                  ? ValueListenableBuilder<int>(
                      valueListenable: unreadNotifier,
                      builder: (context, unreadCount, _) => AppHeader(
                        city: _city,
                        onLocationTap: () => showLocationPickerSheet(context),
                        onNotificationTap: _openNotifications,
                        unreadNotificationsCount: unreadCount,
                        scrollProgress: headerProgress,
                      ),
                    )
                  : AppHeader(
                      city: _city,
                      onLocationTap: () => showLocationPickerSheet(context),
                      onNotificationTap: _openNotifications,
                      scrollProgress: headerProgress,
                    ),
            ),
            body: child,
          ),
        );
      },
      child: RefreshIndicator(
        edgeOffset: topInset + 56,
        color: AppColors.primary,
        backgroundColor: AppColors.surfaceHigh,
        onRefresh: _fetchHomeData,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(top: topInset + 56, bottom: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xs),
              _buildSearchBar(),
              const SizedBox(height: AppSpacing.lg),
              _buildBanners(),
              const SizedBox(height: 20),
              SectionHeader(
                title: 'Kategori',
                onSeeAll: () => _openSearch(),
              ),
              _buildResellTypeTiles(),
              const SizedBox(height: AppSpacing.md),
              _buildQuickFilterBar(),
              _buildEndingSoonSection(),
              const SizedBox(height: 20),
              _buildPopularEventsSection(),
              const SizedBox(height: AppSpacing.xs),
              _buildRecentSection(),
            ],
          ),
        ),
      ),
    );
  }
}
