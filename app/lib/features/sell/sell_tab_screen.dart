import 'package:flutter/material.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/network/api_error.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../events/event_picker_sheet.dart';
import '../events/event_repository.dart';
import '../listings/listing_detail_screen.dart';
import '../listings/listing_models.dart';
import '../listings/listing_repository.dart';
import 'sell_screen.dart';

/// Halaman utama tab Sell:
/// Menampilkan daftar penjualan tiket pengguna ("Penjualan"), kontrol stok,
/// konfirmasi, edit/hapus, serta tombol "+ Jual Tiket" untuk membuka alur posting.
class SellTabScreen extends StatefulWidget {
  const SellTabScreen({
    super.key,
    this.listingRepository,
    this.eventRepository,
    this.pickPhotoBytes,
  });

  final ListingRepository? listingRepository;
  final EventRepository? eventRepository;
  final PosterBytesPicker? pickPhotoBytes;

  @override
  State<SellTabScreen> createState() => _SellTabScreenState();
}

class _SellTabScreenState extends State<SellTabScreen> {
  late ListingRepository _listingRepo;
  bool _repoInitialized = false;

  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  String? _statusFilter;
  List<ListingItem> _listings = [];
  bool _loading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final scrolled = _scrollController.offset > 8;
    if (scrolled != _isScrolled) {
      setState(() => _isScrolled = scrolled);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_repoInitialized) {
      final auth = AuthScope.of(context);
      _listingRepo = widget.listingRepository ??
          ListingRepository(auth.repository.client);
      _repoInitialized = true;
      _fetchMyListings();
    }
  }

  Future<void> _fetchMyListings() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final items = await _listingRepo.getMyListings(
        status: _statusFilter,
      );
      if (!mounted) return;
      setState(() {
        _listings = items;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat daftar penjualan. Coba lagi nanti.';
        _loading = false;
      });
    }
  }

  Future<void> _openSellWizard() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SellScreen(
          eventRepository: widget.eventRepository,
          listingRepository: _listingRepo,
          pickPhotoBytes: widget.pickPhotoBytes,
          onPosted: () {
            Navigator.of(context).pop();
          },
        ),
      ),
    );
    if (mounted) {
      _fetchMyListings();
    }
  }

  void _openListingDetail(ListingItem item) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ListingDetailScreen(
          listingId: item.id,
          initialItem: item,
        ),
      ),
    );
  }

  Future<void> _onUpdateStock(ListingItem item, int newTerjual) async {
    try {
      final updated = await _listingRepo.updateStock(item.id, newTerjual);
      if (!mounted) return;
      setState(() {
        final idx = _listings.indexWhere((x) => x.id == item.id);
        if (idx != -1) {
          _listings[idx] = updated;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok tiket berhasil diperbarui.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  RoundedRectangleBorder get _dialogShape => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.hairline),
      );

  Future<void> _showChangeStockDialog(ListingItem item) async {
    int currentSold = item.jumlahTerjual;
    final total = item.jumlahTotal;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: _dialogShape,
          title: Text('Ubah Jumlah Terjual', style: AppTextStyles.titleMedium),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.event.nama,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: currentSold > 0
                        ? () => setDialogState(() => currentSold--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    iconSize: 32,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    '$currentSold',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  IconButton(
                    onPressed: currentSold < total
                        ? () => setDialogState(() => currentSold++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    iconSize: 32,
                    color: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Tersedia: ${total - currentSold} / Total: $total',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                if (currentSold != item.jumlahTerjual) {
                  _onUpdateStock(item, currentSold);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onMarkAllSold(ListingItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: _dialogShape,
        title: Text('Tandai Terjual Semua?', style: AppTextStyles.titleMedium),
        content: Text(
          'Semua ${item.jumlahTotal} tiket untuk "${item.event.nama}" akan ditandai terjual.',
          style: AppTextStyles.bodySmall
              .copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
            child: const Text('Tandai Terjual'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _onUpdateStock(item, item.jumlahTotal);
    }
  }

  Future<void> _onConfirmListing(ListingItem item) async {
    try {
      final confirmedAt = await _listingRepo.confirmListing(item.id);
      if (!mounted) return;
      setState(() {
        final idx = _listings.indexWhere((x) => x.id == item.id);
        if (idx != -1) {
          _listings[idx] = item.copyWith(confirmedAt: confirmedAt);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ketersediaan tiket berhasil dikonfirmasi!'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _onDeleteListing(ListingItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: _dialogShape,
        title: Text('Hapus Listing Tiket?', style: AppTextStyles.titleMedium),
        content: Text(
          'Listing "${item.event.nama}" akan dihapus. Tindakan ini tidak dapat dibatalkan.',
          style: AppTextStyles.bodySmall
              .copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.urgent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _listingRepo.deleteListing(item.id);
        if (!mounted) return;
        setState(() {
          _listings.removeWhere((x) => x.id == item.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listing berhasil dihapus.')),
        );
      } on ApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _showEditDialog(ListingItem item) async {
    final hargaController =
        TextEditingController(text: item.harga.toString());
    final hargaAsliController = TextEditingController(
      text: item.hargaAsli != null ? item.hargaAsli.toString() : '',
    );
    final catatanController = TextEditingController(text: item.catatan ?? '');
    var izinkanWa = item.izinkanWa;
    String? editError;

    final messenger = ScaffoldMessenger.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetAnimationStyle,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        side: BorderSide(color: AppColors.hairline),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.sm,
            AppSpacing.screenH,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.hairline,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Edit Listing', style: AppTextStyles.titleMedium),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  item.event.nama,
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: hargaController,
                  label: 'Harga jual per tiket (Rp)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: hargaAsliController,
                  label: 'Harga asli / beli (opsional, Rp)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: catatanController,
                  label: 'Catatan tambahan (opsional)',
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  decoration: BoxDecoration(
                    gradient: AppColors.cardGradient,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: izinkanWa,
                    onChanged: (v) => setModalState(() => izinkanWa = v),
                    activeThumbColor: AppColors.primary,
                    title: Text(
                      'Izinkan lanjut via WhatsApp',
                      style: AppTextStyles.bodySmall,
                    ),
                  ),
                ),
                if (editError != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    editError!,
                    style:
                        AppTextStyles.caption.copyWith(color: AppColors.urgent),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: 'Simpan Perubahan',
                  onPressed: () async {
                    final h = int.tryParse(hargaController.text.trim());
                    if (h == null || h <= 0) {
                      setModalState(() {
                        editError = 'Harga harus lebih dari 0.';
                      });
                      return;
                    }
                    final haText = hargaAsliController.text.trim();
                    final ha = haText.isNotEmpty ? int.tryParse(haText) : null;

                    final payload = {
                      'harga': h,
                      'harga_asli': ha,
                      'catatan': catatanController.text.trim().isEmpty
                          ? null
                          : catatanController.text.trim(),
                      'izinkan_wa': izinkanWa,
                    };

                    try {
                      final updated =
                          await _listingRepo.updateListing(item.id, payload);
                      if (!mounted) return;
                      setState(() {
                        final idx =
                            _listings.indexWhere((x) => x.id == item.id);
                        if (idx != -1) {
                          _listings[idx] = updated;
                        }
                      });
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Listing berhasil diperbarui.'),
                        ),
                      );
                    } on ApiException catch (e) {
                      setModalState(() {
                        editError = e.message;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Scroll-aware header: Judul & Tombol + Jual Tiket
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: _isScrolled ? AppColors.bg : Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: _isScrolled
                        ? AppColors.hairline
                        : Colors.transparent,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      AppSpacing.md,
                      AppSpacing.screenH,
                      AppSpacing.sm,
                    ),
                    child: SizedBox(
                      height: 44,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              'Penjualan',
                              style: AppTextStyles.titleLarge,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          ElevatedButton.icon(
                            onPressed: _openSellWizard,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(
                              'Jual Tiket',
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.onPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              elevation: 0,
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.xs,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.full),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Sub-filter status (seragam dengan Search & EventDetail)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      2,
                      AppSpacing.screenH,
                      AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        _StatusFilterChip(
                          label: 'Semua',
                          isSelected: _statusFilter == null,
                          onTap: () {
                            if (_statusFilter != null) {
                              setState(() => _statusFilter = null);
                              _fetchMyListings();
                            }
                          },
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _StatusFilterChip(
                          label: 'Tersedia',
                          isSelected: _statusFilter == 'tersedia',
                          onTap: () {
                            if (_statusFilter != 'tersedia') {
                              setState(() => _statusFilter = 'tersedia');
                              _fetchMyListings();
                            }
                          },
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _StatusFilterChip(
                          label: 'Terjual',
                          isSelected: _statusFilter == 'terjual',
                          onTap: () {
                            if (_statusFilter != 'terjual') {
                              setState(() => _statusFilter = 'terjual');
                              _fetchMyListings();
                            }
                          },
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _StatusFilterChip(
                          label: 'Kedaluwarsa',
                          isSelected: _statusFilter == 'kedaluwarsa',
                          onTap: () {
                            if (_statusFilter != 'kedaluwarsa') {
                              setState(() => _statusFilter = 'kedaluwarsa');
                              _fetchMyListings();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Konten Daftar Tiket Penjualan
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenH),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppColors.urgent,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _errorMessage!,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: _fetchMyListings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                ),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_listings.isEmpty) {
      return RefreshIndicator(
        onRefresh: _fetchMyListings,
        color: AppColors.primary,
        child: ListView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.55,
              child: EmptyState(
                icon: Icons.sell_outlined,
                message: _statusFilter == null
                    ? 'Punya tiket lebih? Jual tiketmu sekarang dan temukan pembeli dengan mudah.'
                    : 'Tidak ada tiket dengan status "$_statusFilter".',
                actionLabel: 'Jual Tiket Sekarang',
                onAction: _openSellWizard,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchMyListings,
      color: AppColors.primary,
      child: ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.xs,
          AppSpacing.screenH,
          AppSpacing.xl,
        ),
        itemCount: _listings.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, i) {
          final item = _listings[i];
          return _SellingCard(
            listing: item,
            onOpenDetail: () => _openListingDetail(item),
            onChangeStock: () => _showChangeStockDialog(item),
            onMarkAllSold: () => _onMarkAllSold(item),
            onConfirmAvailable: () => _onConfirmListing(item),
            onEdit: () => _showEditDialog(item),
            onDelete: () => _onDeleteListing(item),
          );
        },
      ),
    );
  }
}

class _SellingCard extends StatelessWidget {
  const _SellingCard({
    required this.listing,
    required this.onOpenDetail,
    required this.onChangeStock,
    required this.onMarkAllSold,
    required this.onConfirmAvailable,
    required this.onEdit,
    required this.onDelete,
  });

  final ListingItem listing;
  final VoidCallback onOpenDetail;
  final VoidCallback onChangeStock;
  final VoidCallback onMarkAllSold;
  final VoidCallback onConfirmAvailable;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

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
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final d = days[dt.weekday - 1];
    final m = months[dt.month - 1];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d, ${dt.day} $m · $hh.$mm';
  }

  @override
  Widget build(BuildContext context) {
    final isTersedia = listing.status == 'tersedia';
    final hasAvailable = listing.jumlahTersedia > 0;
    final hasDiscount =
        listing.hargaAsli != null && listing.hargaAsli! > listing.harga;
    final discountPct = hasDiscount
        ? (((listing.hargaAsli! - listing.harga) / listing.hargaAsli!) * 100)
            .round()
        : 0;
    final hoursUntilEvent =
        listing.waktuAcara.difference(DateTime.now()).inHours;
    final isSoon = hoursUntilEvent >= 0 && hoursUntilEvent < 24;

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppElevation.floating,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Area informasi utama (bisa diketuk untuk melihat detail tiket)
          InkWell(
            onTap: onOpenDetail,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.lg),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EventPoster(
                        title: listing.event.nama,
                        posterUrl: listing.event.posterUrl,
                        categorySlug: listing.event.categorySlug,
                        width: 66,
                        borderRadius: AppRadius.md,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    listing.event.nama,
                                    style: AppTextStyles.label.copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                ListingStatusBadge(status: listing.status),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 13,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    '${listing.venueNama} · ${listing.kota}',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 13,
                                  color: isSoon
                                      ? AppColors.urgent
                                      : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    _formatDate(listing.waktuAcara),
                                    style: AppTextStyles.caption.copyWith(
                                      color: isSoon
                                          ? AppColors.urgent
                                          : AppColors.textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Divider(height: 1, color: AppColors.hairline),
                  const SizedBox(height: AppSpacing.sm),

                  // Harga (fokus Biru-Teal) & Informasi Stok
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (hasDiscount)
                              Row(
                                children: [
                                  Text(
                                    _formatPrice(listing.hargaAsli!),
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.textSecondary,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                  if (discountPct > 0) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      '-$discountPct%',
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            Text(
                              _formatPrice(listing.harga),
                              style: AppTextStyles.titleMedium.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${listing.jumlahTersedia} sisa / ${listing.jumlahTotal} total',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: hasAvailable
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${listing.jumlahTerjual} terjual',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (listing.confirmedAt != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          size: 13,
                          color: AppColors.primary.withValues(alpha: 0.85),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Dikonfirmasi ${_formatDate(listing.confirmedAt!)}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Baris aksi tunggal yang seimbang (full-width) + menu opsi sekunder
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CardActionButton(
                    icon: Icons.tune_rounded,
                    label: 'Ubah Stok',
                    onTap: onChangeStock,
                  ),
                ),
                if (isTersedia) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _CardActionButton(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Konfirmasi',
                      isAccent: true,
                      onTap: onConfirmAvailable,
                    ),
                  ),
                ],
                const SizedBox(width: AppSpacing.xs),
                _CardMoreMenuButton(
                  canMarkAllSold: hasAvailable && isTersedia,
                  onOpenDetail: onOpenDetail,
                  onMarkAllSold: onMarkAllSold,
                  onEdit: onEdit,
                  onDelete: onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardActionButton extends StatelessWidget {
  const _CardActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isAccent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isAccent;

  @override
  Widget build(BuildContext context) {
    final bgColor = isAccent
        ? AppColors.primary.withValues(alpha: 0.14)
        : AppColors.surfaceHigh;
    final borderColor = isAccent ? AppColors.outlineTeal : AppColors.hairline;
    final fgColor = isAccent ? AppColors.primary : AppColors.textPrimary;

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.full),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: fgColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: AppTextStyles.caption.copyWith(
                      color: fgColor,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardMoreMenuButton extends StatelessWidget {
  const _CardMoreMenuButton({
    required this.canMarkAllSold,
    required this.onOpenDetail,
    required this.onMarkAllSold,
    required this.onEdit,
    required this.onDelete,
  });

  final bool canMarkAllSold;
  final VoidCallback onOpenDetail;
  final VoidCallback onMarkAllSold;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.hairline),
      ),
      child: PopupMenuButton<String>(
        tooltip: 'Opsi lainnya',
        padding: EdgeInsets.zero,
        icon: const Icon(
          Icons.more_horiz_rounded,
          size: 20,
          color: AppColors.textPrimary,
        ),
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.hairline),
        ),
        onSelected: (value) {
          switch (value) {
            case 'detail':
              onOpenDetail();
              break;
            case 'sold_all':
              onMarkAllSold();
              break;
            case 'edit':
              onEdit();
              break;
            case 'delete':
              onDelete();
              break;
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'detail',
            child: Row(
              children: [
                const Icon(
                  Icons.visibility_outlined,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('Lihat Detail Tiket', style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          if (canMarkAllSold)
            PopupMenuItem(
              value: 'sold_all',
              child: Row(
                children: [
                  const Icon(
                    Icons.done_all_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text('Tandai Terjual Semua', style: AppTextStyles.bodySmall),
                ],
              ),
            ),
          PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('Edit Listing', style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppColors.urgent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Hapus Listing',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.urgent),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.14)
              : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: isSelected ? AppColors.outlineTeal : AppColors.hairline,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: isSelected ? AppColors.primary : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
