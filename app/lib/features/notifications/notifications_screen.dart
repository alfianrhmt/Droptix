import 'package:flutter/material.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/auth/token_storage.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../chat/chat_socket_service.dart';
import '../events/event_detail_screen.dart';
import '../listings/listing_detail_screen.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

/// Halaman daftar notifikasi in-app (tiket baru dari Pantau Tiket / event_alerts).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    this.notificationRepository,
    this.socketService,
  });

  final NotificationRepository? notificationRepository;
  final ChatSocketService? socketService;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late NotificationRepository _repo;
  bool _repoInitialized = false;

  final ScrollController _scrollController = ScrollController();
  double _scrollOffset = 0;

  List<AppNotificationItem> _items = [];
  int _unreadCount = 0;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset.clamp(0.0, 140.0);
    if ((offset - _scrollOffset).abs() > 1.5) {
      setState(() => _scrollOffset = offset);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_repoInitialized) {
      final client = AuthScope.maybeOf(context)?.repository.client ??
          ApiClient(tokenStorage: TokenStorage());
      _repo = widget.notificationRepository ?? NotificationRepository(client);
      _repoInitialized = true;
      _fetchNotifications();
    }
  }

  Future<void> _fetchNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await _repo.getNotifications();
      if (mounted) {
        setState(() {
          _items = result.items;
          _unreadCount = result.unreadCount;
          _isLoading = false;
        });
        widget.socketService?.setUnreadNotificationsCount(result.unreadCount);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _handleMarkAllAsRead() async {
    if (_unreadCount == 0) return;
    setState(() {
      _items = _items.map((n) => n.copyWith(isRead: true)).toList();
      _unreadCount = 0;
    });
    widget.socketService?.setUnreadNotificationsCount(0);
    try {
      await _repo.markAllAsRead();
    } catch (_) {
      _fetchNotifications();
    }
  }

  Future<void> _handleNotificationTap(AppNotificationItem item) async {
    if (!item.isRead) {
      setState(() {
        _items = _items
            .map((n) => n.id == item.id ? n.copyWith(isRead: true) : n)
            .toList();
        _unreadCount = (_unreadCount - 1).clamp(0, 9999);
      });
      widget.socketService?.setUnreadNotificationsCount(_unreadCount);
      _repo.markAsRead(item.id).catchError((_) {});
    }

    if (!mounted) return;
    if (item.listingId != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListingDetailScreen(listingId: item.listingId!),
        ),
      );
    } else if (item.eventId != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EventDetailScreen(eventId: item.eventId!),
        ),
      );
    }
  }

  String _formatRelativeTime(DateTime createdAt) {
    final diff = DateTime.now().difference(createdAt.toLocal());
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m lalu';
    if (diff.inHours < 24) return '${diff.inHours}j lalu';
    if (diff.inDays < 7) return '${diff.inDays}h lalu';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final local = createdAt.toLocal();
    return '${local.day} ${months[local.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final isScrolled = _scrollOffset > 8;
    final glowOpacity = (1.0 - (_scrollOffset / 120.0)).clamp(0.0, 1.0);

    return AppBackground(
      glowOpacity: glowOpacity,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Scroll-aware header serasi dengan EventDetail & Sell
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: isScrolled ? AppColors.bg : Colors.transparent,
                  border: Border(
                    bottom: BorderSide(
                      color: isScrolled
                          ? AppColors.hairline
                          : Colors.transparent,
                    ),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  AppSpacing.sm,
                  AppSpacing.screenH,
                  AppSpacing.sm,
                ),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.hairline),
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.textPrimary,
                            size: 20,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Notifikasi',
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_unreadCount > 0) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Material(
                          color: AppColors.primary.withValues(alpha: 0.14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            side: const BorderSide(
                              color: AppColors.outlineTeal,
                            ),
                          ),
                          child: InkWell(
                            onTap: _handleMarkAllAsRead,
                            borderRadius:
                                BorderRadius.circular(AppRadius.full),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              child: Text(
                                'Tandai dibaca',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.only(top: AppSpacing.md),
        child: LoadingState(itemCount: 4),
      );
    }

    if (_errorMessage != null) {
      return ErrorState(
        message: _errorMessage!,
        onRetry: _fetchNotifications,
      );
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surfaceHigh,
        onRefresh: _fetchNotifications,
        child: ListView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.65,
              child: const EmptyState(
                icon: Icons.notifications_none_rounded,
                message:
                    'Belum ada notifikasi.\nAktifkan "Pantau Tiket" di halaman acara agar kami beritahu saat tiket baru tersedia.',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceHigh,
      onRefresh: _fetchNotifications,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.xs,
          AppSpacing.screenH,
          AppSpacing.xl,
        ),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final item = _items[index];
          return _buildNotificationCard(item);
        },
      ),
    );
  }

  Widget _buildNotificationCard(AppNotificationItem item) {
    final isUnread = !item.isRead;
    final hasTarget = item.listingId != null || item.eventId != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        gradient: isUnread ? null : AppColors.cardGradient,
        color: isUnread ? AppColors.primary.withValues(alpha: 0.09) : null,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isUnread ? AppColors.outlineTeal : AppColors.hairline,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _handleNotificationTap(item),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thumbnail konsentris 52x52 (radius 12 di dalam kartu radius 20)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: item.eventPosterUrl != null &&
                            item.eventPosterUrl!.isNotEmpty
                        ? EventPoster(
                            title: item.eventName ?? item.title,
                            posterUrl: item.eventPosterUrl,
                            width: 52,
                            borderRadius: AppRadius.md,
                          )
                        : Container(
                            decoration: BoxDecoration(
                              color: isUnread
                                  ? AppColors.primary.withValues(alpha: 0.16)
                                  : AppColors.surfaceHigh,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.md),
                            ),
                            child: const Icon(
                              Icons.confirmation_number_outlined,
                              color: AppColors.primary,
                              size: 22,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),

                // Konten notifikasi
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (isUnread) ...[
                            Container(
                              width: 7,
                              height: 7,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.55),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          Expanded(
                            child: Text(
                              item.title,
                              style: AppTextStyles.label.copyWith(
                                color: isUnread
                                    ? AppColors.primary
                                    : AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            _formatRelativeTime(item.createdAt),
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              item.body,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: isUnread
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                                height: 1.35,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (hasTarget) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ],
                      ),
                    ],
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
