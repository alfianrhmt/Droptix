import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import 'countdown_timer.dart';

// ---------------------------------------------------------------------------
// UnreadBadge
// ---------------------------------------------------------------------------

/// Lingkaran merah dengan angka. Tampilkan "9+" untuk angka > 9.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final label = count > 9 ? '9+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: const BoxDecoration(
        color: AppColors.urgent,
        borderRadius: BorderRadius.all(Radius.circular(999)),
      ),
      child: Center(
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            height: 1,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CountdownBadge
// ---------------------------------------------------------------------------

/// Format waktu sesuai DESIGN.md:
/// - < 3 jam   → "2j 15m lagi"
/// - Hari ini  → "Hari ini 19.30"
/// - Lainnya   → "Sab, 14 Feb"
class CountdownBadge extends StatelessWidget {
  const CountdownBadge({
    super.key,
    required this.eventDate,
    this.neutralIfNotUrgent = false,
  });

  final DateTime eventDate;
  final bool neutralIfNotUrgent;

  String _format(DateTime now) {
    final diff = eventDate.difference(now);
    if (diff.isNegative) return _dayLabel(now);
    if (diff.inHours < 3) {
      final h = diff.inHours;
      final m = diff.inMinutes % 60;
      if (h > 0) return '${h}j ${m}m lagi';
      return '${m}m lagi';
    }
    final today = DateTime(now.year, now.month, now.day);
    final evDay = DateTime(eventDate.year, eventDate.month, eventDate.day);
    if (evDay == today) {
      final hh = eventDate.hour.toString().padLeft(2, '0');
      final mm = eventDate.minute.toString().padLeft(2, '0');
      return 'Hari ini $hh.$mm';
    }
    return _dayLabel(now);
  }

  String _dayLabel(DateTime now) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final d = days[eventDate.weekday - 1];
    final m = months[eventDate.month - 1];
    return '$d, ${eventDate.day} $m';
  }

  @override
  Widget build(BuildContext context) {
    // Coba ambil timer bersama; fallback ke DateTime.now() jika tidak ada.
    DateTime now;
    try {
      now = CountdownTimer.of(context).now;
    } catch (_) {
      now = DateTime.now();
    }
    final diff = eventDate.difference(now);
    final isUrgent = !diff.isNegative && diff.inHours < 3;
    final color = (neutralIfNotUrgent && !isUrgent)
        ? AppColors.textSecondary
        : AppColors.urgent;
    return Text(
      _format(now),
      style: AppTextStyles.caption.copyWith(color: color),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

// ---------------------------------------------------------------------------
// LastMinuteTimer (hitung mundur live khusus tiket Last-Minute)
// ---------------------------------------------------------------------------

/// Widget hitung mundur live khusus tiket bertipe `last_minute`:
/// - `< 24 jam`: berdetak tiap detik (`04:18:22 lagi`) dengan `tabularFigures`
/// - `>= 24 jam`: tampil ringkas (`2h 11j 15m lagi`) berdetak tiap menit
class LastMinuteTimer extends StatefulWidget {
  const LastMinuteTimer({
    super.key,
    required this.eventDate,
    this.showIcon = true,
    this.prefix,
  });

  final DateTime eventDate;
  final bool showIcon;
  final String? prefix;

  @override
  State<LastMinuteTimer> createState() => _LastMinuteTimerState();
}

class _LastMinuteTimerState extends State<LastMinuteTimer> {
  Timer? _secondTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant LastMinuteTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventDate != widget.eventDate) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    _secondTimer?.cancel();
    _secondTimer = null;
    _now = DateTime.now();
    final diff = widget.eventDate.difference(_now);
    if (!diff.isNegative && diff.inHours < 24) {
      _secondTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final next = DateTime.now();
        final remaining = widget.eventDate.difference(next);
        setState(() => _now = next);
        if (remaining.isNegative) {
          _secondTimer?.cancel();
          _secondTimer = null;
        }
      });
    }
  }

  @override
  void dispose() {
    _secondTimer?.cancel();
    super.dispose();
  }

  String _formatRemaining(DateTime now) {
    final diff = widget.eventDate.difference(now);
    if (diff.isNegative) return 'Sudah dimulai';
    if (diff.inHours < 24) {
      final hh = diff.inHours.toString().padLeft(2, '0');
      final mm = (diff.inMinutes % 60).toString().padLeft(2, '0');
      final ss = (diff.inSeconds % 60).toString().padLeft(2, '0');
      return '$hh:$mm:$ss lagi';
    }
    final d = diff.inDays;
    final h = diff.inHours % 24;
    final m = diff.inMinutes % 60;
    return '${d}h ${h}j ${m}m lagi';
  }

  @override
  Widget build(BuildContext context) {
    DateTime currentNow = _now;
    if (_secondTimer == null) {
      try {
        currentNow = CountdownTimer.of(context).now;
      } catch (_) {
        currentNow = _now;
      }
    }
    final diff = widget.eventDate.difference(currentNow);
    final isUnder24h = !diff.isNegative && diff.inHours < 24;
    final label = _formatRemaining(currentNow);
    final text = widget.prefix != null ? '${widget.prefix} $label' : label;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showIcon) ...[
          Icon(
            isUnder24h
                ? Icons.timer_outlined
                : Icons.local_fire_department_rounded,
            size: 13,
            color: AppColors.urgent,
          ),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.urgent,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// Pill countdown menyala untuk halaman Detail Tiket khusus listing Last-Minute.
class LastMinuteBannerPill extends StatelessWidget {
  const LastMinuteBannerPill({
    super.key,
    required this.eventDate,
  });

  final DateTime eventDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.urgent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: AppColors.urgent.withValues(alpha: 0.35),
        ),
      ),
      child: LastMinuteTimer(
        eventDate: eventDate,
        prefix: 'Last-Minute ·',
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// TypeBadge
// ---------------------------------------------------------------------------

enum TicketType { limited, lastMinute }

/// Badge jenis tiket: Limited (outline primary) atau Last-Minute (teks + isi urgent 15%).
class TypeBadge extends StatelessWidget {
  const TypeBadge({super.key, required this.type});

  final TicketType type;

  @override
  Widget build(BuildContext context) {
    if (type == TicketType.limited) {
      return _PillBadge(
        label: 'Limited',
        textColor: AppColors.primary,
        borderColor: AppColors.primary,
        bgColor: Colors.transparent,
      );
    }
    return _PillBadge(
      label: 'Last-Minute',
      textColor: AppColors.urgent,
      borderColor: Colors.transparent,
      bgColor: AppColors.urgent.withAlpha(38), // 15%
    );
  }
}

// ---------------------------------------------------------------------------
// ListingStatusBadge (Tersedia, Terjual, Kedaluwarsa)
// ---------------------------------------------------------------------------

class ListingStatusBadge extends StatelessWidget {
  const ListingStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    switch (status.toLowerCase()) {
      case 'terjual':
        return const _PillBadge(
          label: 'Terjual',
          textColor: AppColors.textSecondary,
          borderColor: AppColors.divider,
          bgColor: Colors.transparent,
        );
      case 'kedaluwarsa':
        return _PillBadge(
          label: 'Kedaluwarsa',
          textColor: AppColors.urgent,
          borderColor: AppColors.urgent,
          bgColor: AppColors.urgent.withAlpha(38),
        );
      case 'tersedia':
      default:
        return const _PillBadge(
          label: 'Tersedia',
          textColor: AppColors.primary,
          borderColor: AppColors.primary,
          bgColor: Colors.transparent,
        );
    }
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({
    required this.label,
    required this.textColor,
    required this.borderColor,
    required this.bgColor,
  });

  final String label;
  final Color textColor;
  final Color borderColor;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(color: textColor),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// NeutralChip (abu-abu: Digital / Fisik, seksi tiket)
// ---------------------------------------------------------------------------

class NeutralChip extends StatelessWidget {
  const NeutralChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.chipInactive,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DiscountBadge (teks success, mis. "-40%")
// ---------------------------------------------------------------------------

class DiscountBadge extends StatelessWidget {
  const DiscountBadge({super.key, required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    if (percent <= 0) return const SizedBox.shrink();
    return Text(
      '-$percent%',
      style: AppTextStyles.label.copyWith(color: AppColors.success),
    );
  }
}

