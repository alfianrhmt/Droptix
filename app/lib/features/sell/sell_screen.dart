import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/location/location_controller.dart';
import '../../core/network/api_error.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../events/event_models.dart';
import '../events/event_picker_sheet.dart';
import '../events/event_repository.dart';
import '../listings/listing_repository.dart';
import '../profile/edit_profile_screen.dart';

/// Alur jual tiket 5 langkah + halaman pratinjau sesuai DESIGN.md bagian 8.
class SellScreen extends StatefulWidget {
  const SellScreen({
    super.key,
    this.initialEvent,
    this.eventRepository,
    this.listingRepository,
    this.pickPhotoBytes,
    this.onPosted,
  });

  final EventItem? initialEvent;
  final EventRepository? eventRepository;
  final ListingRepository? listingRepository;
  final PosterBytesPicker? pickPhotoBytes;
  final VoidCallback? onPosted;

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  // Step 0..4 = Langkah 1..5, Step 5 = Pratinjau
  int _step = 0;

  late EventRepository _eventRepo;
  late ListingRepository _listingRepo;
  bool _reposInitialized = false;

  // Langkah 1: Event, venue, waktu
  EventItem? _selectedEvent;
  List<VenueItem> _venues = const [];
  VenueItem? _selectedVenue;
  bool _useCustomVenue = false;
  bool _editingVenue = false;
  final _customVenueController = TextEditingController();
  final _cityController = TextEditingController();
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  DateTime? _waktuAcara;

  // Langkah 2: Jenis & tipe
  String _jenis = 'limited';
  String _tipe = 'digital';
  final _seksiController = TextEditingController();

  // Langkah 3: Harga & jumlah
  final _hargaController = TextEditingController();
  final _hargaAsliController = TextEditingController();
  int _jumlahTotal = 1;
  bool _satuan = true;

  // Langkah 4: Nama & serah terima
  String _terikatNama = 'tidak';
  final Set<String> _serahTerimaFisik = {'cod'};
  final _lokasiPenjualController = TextEditingController();
  final _catatanController = TextEditingController();

  // Langkah 5: Foto & WhatsApp
  final List<_UploadedPhoto> _photos = [];
  bool _uploadingPhoto = false;
  bool _izinkanWa = false;

  bool _submitting = false;
  String? _stepError;

  static const _stepTitles = [
    'Event & Waktu',
    'Jenis & Tipe',
    'Harga & Jumlah',
    'Serah Terima',
    'Foto & Kontak',
    'Pratinjau',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialEvent != null) {
      _applySelectedEvent(widget.initialEvent!);
    }
  }

  void _applySelectedEvent(EventItem picked) {
    _selectedEvent = picked;
    _stepError = null;
    _editingVenue = false;

    // 1. Venue & Kota otomatis terisi dari template event jika ada
    if (picked.category.isVoucher) {
      _useCustomVenue = true;
      _selectedVenue = null;
      _customVenueController.clear();
      _cityController.clear();
    } else if (picked.venue != null) {
      _useCustomVenue = false;
      _selectedVenue = picked.venue;
      _cityController.text = picked.venue!.kota;
    } else {
      _useCustomVenue = false;
      _selectedVenue = null;
    }

    // 2. Tanggal & Jam
    if (picked.tanggal != null) {
      _selectedDate = DateTime(
        picked.tanggal!.year,
        picked.tanggal!.month,
        picked.tanggal!.day,
      );
      _selectedTime = TimeOfDay(
        hour: picked.tanggal!.hour,
        minute: picked.tanggal!.minute,
      );
    } else if (picked.tanggalOpsi.isNotEmpty) {
      final parsed = DateTime.tryParse(picked.tanggalOpsi.first);
      if (parsed != null) {
        _selectedDate = DateTime(parsed.year, parsed.month, parsed.day);
        _selectedTime = const TimeOfDay(hour: 19, minute: 0);
      }
    }
    _updateWaktuAcara();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_reposInitialized) {
      final client = AuthScope.of(context).repository.client;
      _eventRepo = widget.eventRepository ?? EventRepository(client);
      _listingRepo = widget.listingRepository ?? ListingRepository(client);
      _reposInitialized = true;

      final auth = AuthScope.of(context);
      final location = LocationScope.maybeOf(context);
      final defaultCity = auth.user?.kota ?? location?.city ?? '';
      if (_cityController.text.isEmpty && defaultCity.isNotEmpty) {
        _cityController.text = defaultCity;
      }
      if (_lokasiPenjualController.text.isEmpty && defaultCity.isNotEmpty) {
        _lokasiPenjualController.text = defaultCity;
      }
      _loadVenues();
    }
  }

  @override
  void dispose() {
    _customVenueController.dispose();
    _cityController.dispose();
    _seksiController.dispose();
    _hargaController.dispose();
    _hargaAsliController.dispose();
    _lokasiPenjualController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _loadVenues() async {
    try {
      final location = LocationScope.maybeOf(context);
      final userCity = location?.city ?? AuthScope.maybeOf(context)?.user?.kota ?? 'Surabaya';
      final list = await _eventRepo.getVenues(
        userKota: userCity,
        lat: location?.lat,
        lng: location?.lng,
      );
      if (mounted) setState(() => _venues = list);
    } catch (_) {}
  }

  void _updateWaktuAcara() {
    if (_selectedDate == null) {
      _waktuAcara = null;
      return;
    }
    final time = _selectedTime ?? const TimeOfDay(hour: 19, minute: 0);
    _waktuAcara = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      time.hour,
      time.minute,
    );
  }

  Future<void> _pickEvent() async {
    final picked = await showEventPickerSheet(
      context,
      repository: _eventRepo,
      pickPosterBytes: widget.pickPhotoBytes,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _applySelectedEvent(picked);
    });
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final firstAllowed = DateTime(now.year, now.month, now.day);
    final initial = _selectedDate ?? firstAllowed.add(const Duration(days: 3));
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstAllowed) ? firstAllowed : initial,
      firstDate: firstAllowed,
      lastDate: firstAllowed.add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;
    setState(() {
      _selectedDate = DateTime(date.year, date.month, date.day);
      _updateWaktuAcara();
      _stepError = null;
    });
  }

  Future<void> _pickTime() async {
    final initial = _selectedTime ?? const TimeOfDay(hour: 19, minute: 0);
    final time = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (time == null || !mounted) return;
    setState(() {
      _selectedTime = time;
      _updateWaktuAcara();
      _stepError = null;
    });
  }

  Future<VenueItem?> _showAddVenueDialog() async {
    final nameCtrl = TextEditingController();
    final cityCtrl = TextEditingController(text: _cityController.text.trim());
    final addressCtrl = TextEditingController();
    String? dialogError;
    bool saving = false;
    VenueItem? createdVenue;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: const BorderSide(color: AppColors.hairline),
          ),
          title: Text('Tambah Venue Baru', style: AppTextStyles.titleMedium),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: nameCtrl,
                  label: 'Nama Venue',
                  hintText: 'Contoh: Gelora Bung Tomo',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: cityCtrl,
                  label: 'Kota',
                  hintText: 'Contoh: Surabaya',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: addressCtrl,
                  label: 'Alamat (opsional)',
                  hintText: 'Contoh: Jl. Kauman No. 1',
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    dialogError!,
                    style:
                        AppTextStyles.caption.copyWith(color: AppColors.urgent),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dlgCtx).pop(),
              child: const Text('Batal'),
            ),
            PrimaryButton(
              label: 'Simpan Venue',
              isLoading: saving,
              onPressed: saving
                  ? null
                  : () async {
                      final n = nameCtrl.text.trim();
                      final k = cityCtrl.text.trim();
                      final a = addressCtrl.text.trim();
                      if (n.length < 2) {
                        setDlgState(() =>
                            dialogError = 'Nama venue minimal 2 karakter.');
                        return;
                      }
                      if (k.length < 2) {
                        setDlgState(
                            () => dialogError = 'Kota minimal 2 karakter.');
                        return;
                      }
                      setDlgState(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        final created = await _eventRepo.createVenue(
                          nama: n,
                          kota: k,
                          alamat: a.isEmpty ? null : a,
                        );
                        createdVenue = created;
                        if (!mounted) return;
                        setState(() {
                          if (!_venues.any((v) => v.id == created.id)) {
                            _venues = [..._venues, created];
                          }
                          _selectedVenue = created;
                          _cityController.text = created.kota;
                          _useCustomVenue = false;
                          _editingVenue = false;
                        });
                        if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                      } on ApiException catch (e) {
                        setDlgState(() {
                          dialogError = e.message;
                          saving = false;
                        });
                      } catch (_) {
                        setDlgState(() {
                          dialogError = 'Gagal menyimpan venue.';
                          saving = false;
                        });
                      }
                    },
            ),
          ],
        ),
      ),
    );
    return createdVenue;
  }

  Future<void> _openVenuePicker() async {
    final location = LocationScope.maybeOf(context);
    final userCity = location?.city ?? AuthScope.maybeOf(context)?.user?.kota ?? 'Surabaya';
    final isBioskop = _selectedEvent?.category.slug == 'bioskop';
    final requiresVenue =
        (_selectedEvent?.category.requiresVenue ?? false) || isBioskop;

    final result = await showModalBottomSheet<VenuePickerResult>(
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: kSheetAnimationStyle,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        side: BorderSide(color: AppColors.hairline),
      ),
      builder: (ctx) => VenueSearchSheet(
        venues: _venues,
        selectedVenue: _selectedVenue,
        userCity: userCity,
        allowNone: !requiresVenue,
        onAddNewVenue: _showAddVenueDialog,
        searchRemote: (q) => _eventRepo.getVenues(
          q: q,
          userKota: userCity,
          lat: location?.lat,
          lng: location?.lng,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _selectedVenue = result.venue;
        if (result.venue != null) {
          _cityController.text = result.venue!.kota;
        }
      });
    }
  }

  String _formatIndoDate(DateTime dt) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    final day = days[dt.weekday - 1];
    final month = months[dt.month - 1];
    return '$day, ${dt.day} $month ${dt.year}';
  }

  Future<void> _addTicketPhoto() async {
    if (_photos.length >= 3 || _uploadingPhoto) return;
    final picker = widget.pickPhotoBytes ?? defaultPosterBytesPicker;
    final bytes = await picker();
    if (bytes == null || !mounted) return;

    setState(() {
      _uploadingPhoto = true;
      _stepError = null;
    });
    try {
      final url = await _listingRepo.uploadTicketPhoto(bytes);
      if (!mounted) return;
      setState(() {
        _photos.add(_UploadedPhoto(url: url, bytes: bytes));
        _uploadingPhoto = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stepError = e.message;
        _uploadingPhoto = false;
      });
    }
  }

  bool get _isVoucher => _selectedEvent?.category.isVoucher ?? false;

  String get _effectiveCity {
    if (_useCustomVenue) {
      final manual = _cityController.text.trim();
      if (manual.isNotEmpty) return manual;
      return _isVoucher ? 'Nasional' : '';
    }
    final resolved = _selectedVenue?.kota ??
        _selectedEvent?.venue?.kota ??
        _cityController.text.trim();
    if (resolved.isNotEmpty) return resolved;
    return _isVoucher ? 'Nasional' : '';
  }

  DateTime get _effectiveWaktuAcara {
    if (_waktuAcara != null) return _waktuAcara!;
    if (_selectedDate != null) {
      final time = _selectedTime ?? const TimeOfDay(hour: 23, minute: 59);
      return DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        time.hour,
        time.minute,
      );
    }
    return DateTime.now().add(const Duration(days: 30));
  }

  bool _validateCurrentStep() {
    String? error;
    switch (_step) {
      case 0:
        if (_selectedEvent == null) {
          error = 'Pilih event terlebih dahulu.';
        } else {
          final cat = _selectedEvent!.category;
          final isBioskop = cat.slug == 'bioskop';
          final requiresVenueInSell = cat.requiresVenue || isBioskop;
          final requiresDateInSell = cat.requiresDate || isBioskop;
          final requiresTimeInSell = cat.requiresTime || isBioskop;

          if (requiresVenueInSell && !_useCustomVenue && _selectedVenue == null) {
            error = 'Pilih venue untuk kategori ${cat.nama}.';
          } else if (_useCustomVenue &&
              !cat.isVoucher &&
              _customVenueController.text.trim().isEmpty) {
            error = 'Nama venue wajib diisi.';
          } else if (!cat.isVoucher && _effectiveCity.isEmpty) {
            error = 'Kota acara wajib diisi.';
          } else if (requiresDateInSell && _selectedDate == null) {
            error = isBioskop
                ? 'Pilih tanggal tayang tiket bioskop Anda.'
                : 'Pilih tanggal acara untuk tiket Anda.';
          } else if (requiresTimeInSell && _selectedTime == null) {
            error = 'Pilih jam tayang/acara untuk kategori ${cat.nama}.';
          } else if (_selectedDate != null &&
              _waktuAcara != null &&
              !_waktuAcara!.isAfter(DateTime.now())) {
            error = 'Pilih tanggal & jam acara di masa depan.';
          }
        }
        break;
      case 1:
        break;
      case 2:
        final harga = int.tryParse(_hargaController.text.trim());
        final hargaAsli = _hargaAsliController.text.trim().isEmpty
            ? null
            : int.tryParse(_hargaAsliController.text.trim());
        if (harga == null || harga <= 0) {
          error = 'Masukkan harga jual per tiket yang valid.';
        } else if (_hargaAsliController.text.trim().isNotEmpty &&
            (hargaAsli == null || hargaAsli <= 0)) {
          error = 'Harga asli harus berupa angka lebih dari 0.';
        }
        break;
      case 3:
        if (_tipe == 'fisik') {
          if (_serahTerimaFisik.isEmpty) {
            error = 'Pilih minimal satu metode serah terima (COD atau Ekspedisi).';
          } else if (_lokasiPenjualController.text.trim().isEmpty) {
            error = 'Kota penjual wajib diisi untuk tiket fisik.';
          }
        }
        break;
      case 4:
        final user = AuthScope.of(context).user;
        if (_photos.isEmpty) {
          error = 'Unggah minimal 1 foto bukti tiket.';
        } else if (user == null || (user.kota ?? '').trim().isEmpty) {
          error = 'Lengkapi kota di profil sebelum memposting tiket.';
        } else if (_izinkanWa && (user.noWa ?? '').trim().isEmpty) {
          error = 'Lengkapi nomor WhatsApp di profil untuk mengaktifkan WhatsApp.';
        }
        break;
    }

    setState(() => _stepError = error);
    return error == null;
  }

  void _nextStep() {
    if (!_validateCurrentStep()) return;
    if (_step < 5) {
      setState(() {
        _step++;
        _stepError = null;
      });
    }
  }

  void _prevStep() {
    if (_step > 0) {
      setState(() {
        _step--;
        _stepError = null;
      });
    }
  }

  Map<String, dynamic> _buildPayload() {
    final location = LocationScope.maybeOf(context);
    final harga = int.parse(_hargaController.text.trim());
    final hargaAsli = _hargaAsliController.text.trim().isEmpty
        ? null
        : int.parse(_hargaAsliController.text.trim());
    final seksi = _seksiController.text.trim();
    final catatan = _catatanController.text.trim();

    final customVenue = _customVenueController.text.trim();
    final String? resolvedVenueTeks;
    if (_useCustomVenue) {
      resolvedVenueTeks = customVenue.isNotEmpty
          ? customVenue
          : (_isVoucher ? 'Online / Nasional' : null);
    } else if (_selectedVenue == null &&
        (_isVoucher || _selectedEvent!.category.slug == 'hiburan-lain')) {
      resolvedVenueTeks =
          _isVoucher ? 'Online / Nasional' : 'Lokasi Fleksibel';
    } else {
      resolvedVenueTeks = null;
    }

    return {
      'event_id': _selectedEvent!.id,
      'venue_id': _useCustomVenue ? null : _selectedVenue?.id,
      'venue_teks': resolvedVenueTeks,
      'kota': _effectiveCity.isNotEmpty ? _effectiveCity : 'Nasional',
      'waktu_acara': _effectiveWaktuAcara.toUtc().toIso8601String(),
      'jenis': _jenis,
      'tipe': _tipe,
      'seksi': seksi.isEmpty ? null : seksi,
      'no_kursi': null,
      'harga': harga,
      'harga_asli': hargaAsli,
      'jumlah_total': _jumlahTotal,
      'satuan': _satuan,
      'terikat_nama': _terikatNama,
      'serah_terima': _tipe == 'digital'
          ? ['transfer_eticket']
          : _serahTerimaFisik.toList(),
      'lokasi_penjual_kota':
          _tipe == 'fisik' ? _lokasiPenjualController.text.trim() : null,
      'lokasi_penjual_lat': _tipe == 'fisik' ? location?.lat : null,
      'lokasi_penjual_lng': _tipe == 'fisik' ? location?.lng : null,
      'catatan': catatan.isEmpty ? null : catatan,
      'izinkan_wa': _izinkanWa,
      'photos': _photos.map((p) => p.url).toList(),
    };
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _stepError = null;
    });
    try {
      await _listingRepo.createListing(_buildPayload());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tiket berhasil diposting!')),
      );
      _resetForm();
      widget.onPosted?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stepError = e.message;
        _submitting = false;
      });
    }
  }

  void _resetForm() {
    // Reset semua field termasuk city controllers (tidak di-clear saat init
    // ulang karena didChangeDependencies hanya jalan sekali).
    final auth = AuthScope.of(context);
    final location = LocationScope.maybeOf(context);
    final defaultCity = auth.user?.kota ?? location?.city ?? '';
    setState(() {
      _step = 0;
      _selectedEvent = null;
      _selectedVenue = null;
      _useCustomVenue = false;
      _editingVenue = false;
      _selectedDate = null;
      _selectedTime = null;
      _customVenueController.clear();
      _cityController.text = defaultCity;
      _waktuAcara = null;
      _jenis = 'limited';
      _tipe = 'digital';
      _seksiController.clear();
      _hargaController.clear();
      _hargaAsliController.clear();
      _jumlahTotal = 1;
      _satuan = true;
      _terikatNama = 'tidak';
      _serahTerimaFisik
        ..clear()
        ..add('cod');
      _lokasiPenjualController.text = defaultCity;
      _catatanController.clear();
      _photos.clear();
      _izinkanWa = false;
      _submitting = false; // juga direset di sini agar tombol tidak freeze
      _stepError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_step > 0) {
          _prevStep();
        }
      },
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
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
                              onPressed: _submitting
                                  ? null
                                  : () {
                                      if (_step > 0) {
                                        _prevStep();
                                      } else {
                                        Navigator.of(context).maybePop();
                                      }
                                    },
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                size: 20,
                              ),
                              color: AppColors.textPrimary,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _step < 5
                                      ? 'Jual Tiket (${_step + 1}/5)'
                                      : 'Pratinjau Listing',
                                  style: AppTextStyles.titleLarge,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (_step < 5) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    _stepTitles[_step],
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _StepProgressBar(currentStep: _step, totalSteps: 6),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      AppSpacing.sm,
                      AppSpacing.screenH,
                      AppSpacing.lg,
                    ),
                    child: _buildStepBody(),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.bg.withValues(alpha: 0.94),
                    border: const Border(
                      top: BorderSide(color: AppColors.hairline),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    AppSpacing.sm,
                    AppSpacing.screenH,
                    AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_stepError != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: AppColors.urgent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(
                              color: AppColors.urgent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 16,
                                color: AppColors.urgent,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  _stepError!,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.urgent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      PrimaryButton(
                        label: _step < 5 ? 'Lanjut' : 'Posting Tiket',
                        isLoading: _submitting,
                        onPressed: _step < 5 ? _nextStep : _submit,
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

  Widget _buildStepBody() {
    return switch (_step) {
      0 => _buildStep1EventVenueTime(),
      1 => _buildStep2TypeAndSeat(),
      2 => _buildStep3PriceAndQty(),
      3 => _buildStep4Handover(),
      4 => _buildStep5PhotosAndWa(),
      _ => _buildPreview(),
    };
  }

  Widget _buildStep1EventVenueTime() {
    final cat = _selectedEvent?.category;
    final isBioskop = cat?.slug == 'bioskop';
    final requiresVenue = (cat?.requiresVenue ?? true) || isBioskop;
    final requiresDate = (cat?.requiresDate ?? true) || isBioskop;
    final requiresTime = (cat?.requiresTime ?? true) || isBioskop;

    final hasEventVenue = _selectedEvent?.venue != null;
    final hasEventDates = _selectedEvent != null &&
        (_selectedEvent!.tanggalOpsi.isNotEmpty ||
            _selectedEvent!.tanggal != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_isVoucher ? 'Voucher / Brand' : 'Event', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: _pickEvent,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: AppColors.cardGradient,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: _selectedEvent != null
                    ? AppColors.outlineTeal
                    : AppColors.hairline,
              ),
              boxShadow: AppElevation.floating,
            ),
            child: _selectedEvent == null
                ? Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Icon(
                          Icons.search_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Pilih atau tambah event...',
                          style: AppTextStyles.body
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.textSecondary),
                    ],
                  )
                : Row(
                    children: [
                      EventPoster(
                        title: _selectedEvent!.nama,
                        posterUrl: _selectedEvent!.posterUrl,
                        categorySlug: _selectedEvent!.category.slug,
                        width: 48,
                        borderRadius: AppRadius.md,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedEvent!.nama,
                              style: AppTextStyles.body
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _selectedEvent!.category.nama,
                              style: AppTextStyles.caption
                                  .copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit_outlined,
                          color: AppColors.primary, size: 18),
                    ],
                  ),
          ),
        ),
        if (_selectedEvent == null) ...[
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Pilih event terlebih dahulu untuk mengisi detail tiket.',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: AppSpacing.md),

          // Section Venue / Merchant
          if (_isVoucher) ...[
            AppTextField(
              controller: _customVenueController,
              label: 'Merchant / Lokasi penukaran (opsional)',
              hintText: 'Kosongkan jika Online / Nasional',
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _cityController,
              label: 'Kota penukaran (opsional)',
              hintText: 'Kosongkan jika berlaku Nasional',
            ),
          ] else if (hasEventVenue && !_editingVenue) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Venue',
                    style: AppTextStyles.label,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _editingVenue = true;
                      _selectedVenue = null;
                    });
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                  child: Text(
                    'Ubah venue',
                    style:
                        AppTextStyles.caption.copyWith(color: AppColors.primary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                gradient: AppColors.cardGradient,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.outlineTeal),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedVenue?.nama ?? _selectedEvent!.venue!.nama,
                          style: AppTextStyles.body
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_effectiveCity • Sesuai event',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    requiresVenue ? 'Venue (wajib)' : 'Venue (opsional)',
                    style: AppTextStyles.label,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _useCustomVenue = !_useCustomVenue;
                      if (_useCustomVenue) _selectedVenue = null;
                    });
                  },
                  child: Text(
                    _useCustomVenue ? 'Pilih dari daftar' : 'Venue lainnya',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.primary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (_useCustomVenue) ...[
              AppTextField(
                controller: _customVenueController,
                label: 'Nama venue manual',
                hintText: 'Mis. Gelora Bung Tomo',
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _cityController,
                label: 'Kota acara',
                hintText: 'Contoh: Surabaya',
              ),
            ] else ...[
              InkWell(
                onTap: _openVenuePicker,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppColors.cardGradient,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: _selectedVenue != null
                          ? AppColors.outlineTeal
                          : AppColors.hairline,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: _selectedVenue != null
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _selectedVenue != null
                              ? '${_selectedVenue!.nama} (${_selectedVenue!.kota})'
                              : 'Cari atau pilih venue...',
                          style: AppTextStyles.body.copyWith(
                            color: _selectedVenue != null
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontWeight: _selectedVenue != null
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(
                        Icons.arrow_drop_down_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.md),

          // Section Tanggal
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _isVoucher
                      ? 'Masa berlaku / expired (opsional)'
                      : (hasEventDates
                          ? 'Tanggal acara'
                          : (requiresDate
                              ? 'Tanggal acara (wajib)'
                              : 'Tanggal acara (opsional)')),
                  style: AppTextStyles.label,
                ),
              ),
              if (!hasEventDates && !requiresDate && _selectedDate != null)
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedDate = null;
                      _updateWaktuAcara();
                    });
                  },
                  icon: const Icon(Icons.close_rounded,
                      size: 14, color: AppColors.urgent),
                  label: Text(
                    'Kosongkan',
                    style:
                        AppTextStyles.caption.copyWith(color: AppColors.urgent),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (_selectedEvent!.tanggalOpsi.isNotEmpty) ...[
            if (_selectedEvent!.tanggalOpsi.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  'Pilih tanggal tiket yang Anda miliki:',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary),
                ),
              ),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final dStr in _selectedEvent!.tanggalOpsi)
                  Builder(
                    builder: (ctx) {
                      final parsed = DateTime.tryParse(dStr);
                      final isSelected = _selectedDate != null &&
                          parsed != null &&
                          _selectedDate!.year == parsed.year &&
                          _selectedDate!.month == parsed.month &&
                          _selectedDate!.day == parsed.day;
                      return ChoiceChip(
                        label: Text(
                          parsed != null ? _formatIndoDate(parsed) : dStr,
                        ),
                        selected: isSelected,
                        showCheckmark: false,
                        backgroundColor: AppColors.surfaceHigh,
                        selectedColor: AppColors.primary.withValues(alpha: 0.14),
                        labelStyle: AppTextStyles.bodySmall.copyWith(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.outlineTeal
                              : AppColors.hairline,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        onSelected: (selected) {
                          if (selected && parsed != null) {
                            setState(() {
                              _selectedDate =
                                  DateTime(parsed.year, parsed.month, parsed.day);
                              _updateWaktuAcara();
                              _stepError = null;
                            });
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickCustomDate,
                    icon: Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                      color: _selectedDate != null
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    label: Text(
                      _selectedDate == null
                          ? (_isVoucher
                              ? 'Pilih tanggal kedaluwarsa (opsional)'
                              : (requiresDate
                                  ? 'Pilih tanggal acara (wajib)'
                                  : 'Pilih tanggal acara (opsional)'))
                          : _formatIndoDate(_selectedDate!),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppTouchTarget.min),
                      backgroundColor: AppColors.surfaceHigh,
                      foregroundColor: _selectedDate != null
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                      side: BorderSide(
                        color: _selectedDate != null
                            ? AppColors.outlineTeal
                            : AppColors.hairline,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                  ),
                ),
                if (!requiresDate && _selectedDate != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  IconButton(
                    tooltip: 'Kosongkan tanggal',
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.urgent),
                    onPressed: () {
                      setState(() {
                        _selectedDate = null;
                        _updateWaktuAcara();
                      });
                    },
                  ),
                ],
              ],
            ),
          ],
          if (!_isVoucher) ...[
          const SizedBox(height: AppSpacing.md),

          // Section Jam
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  requiresTime ? 'Jam acara (wajib)' : 'Jam acara (opsional)',
                  style: AppTextStyles.label,
                ),
              ),
              if (!requiresTime && _selectedTime != null)
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedTime = null;
                      _updateWaktuAcara();
                    });
                  },
                  icon: const Icon(Icons.close_rounded,
                      size: 14, color: AppColors.urgent),
                  label: Text(
                    'Kosongkan',
                    style:
                        AppTextStyles.caption.copyWith(color: AppColors.urgent),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: Icon(
                    Icons.access_time_rounded,
                    size: 18,
                    color: _selectedTime != null
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                  label: Text(
                    _selectedTime == null
                        ? (requiresTime
                            ? 'Pilih jam acara (wajib)'
                            : 'Pilih jam acara (opsional)')
                        : '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')} WIB',
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppTouchTarget.min),
                    backgroundColor: AppColors.surfaceHigh,
                    foregroundColor: _selectedTime != null
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    side: BorderSide(
                      color: _selectedTime != null
                          ? AppColors.outlineTeal
                          : AppColors.hairline,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
              ),
              if (!requiresTime && _selectedTime != null) ...[
                const SizedBox(width: AppSpacing.xs),
                IconButton(
                  tooltip: 'Kosongkan jam',
                  icon: const Icon(Icons.close_rounded,
                      color: AppColors.urgent),
                  onPressed: () {
                    setState(() {
                      _selectedTime = null;
                      _updateWaktuAcara();
                    });
                  },
                ),
              ],
            ],
          ),
          ],
        ],
      ],
    );
  }

  Widget _buildStep2TypeAndSeat() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Jenis resell', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        _OptionCard(
          icon: Icons.local_fire_department_rounded,
          title: 'Limited',
          subtitle:
              'Tiket kategori langka atau sold out di platform resmi, banyak dicari pembeli',
          selected: _jenis == 'limited',
          onTap: () => setState(() => _jenis = 'limited'),
        ),
        const SizedBox(height: AppSpacing.sm),
        _OptionCard(
          icon: Icons.bolt_rounded,
          title: 'Last-Minute',
          subtitle:
              'Jual kilat mendekati hari acara, pasang harga bersaing agar cepat laku sebelum hangus',
          selected: _jenis == 'last_minute',
          onTap: () => setState(() => _jenis = 'last_minute'),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Tipe tiket', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        _OptionCard(
          icon: Icons.qr_code_2_rounded,
          title: 'Digital (E-Ticket)',
          subtitle: 'Dikirim lewat transfer e-ticket / PDF / QR',
          selected: _tipe == 'digital',
          onTap: () => setState(() => _tipe = 'digital'),
        ),
        const SizedBox(height: AppSpacing.sm),
        _OptionCard(
          icon: Icons.confirmation_number_outlined,
          title: 'Fisik',
          subtitle: 'Gelang atau tiket cetak (COD / ekspedisi)',
          selected: _tipe == 'fisik',
          onTap: () => setState(() => _tipe = 'fisik'),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          controller: _seksiController,
          label: _isVoucher
              ? 'Nominal / varian voucher (opsional)'
              : 'Kategori, seksi, atau posisi kursi (opsional)',
          hintText: _isVoucher
              ? 'Mis. Rp 100.000, Deluxe Room'
              : 'Mis. CAT 1, Festival A, E12',
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _isVoucher
              ? 'Isi nominal saldo, tipe kamar hotel, atau syarat penukaran voucher (opsional).'
              : 'Isi informasi tambahan sesuai jenis tiket Anda, seperti kelas tiket, gate/tribun, studio bioskop, atau nomor kursi (opsional).',
          style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildStep3PriceAndQty() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _hargaController,
          label: 'Harga jual per tiket (Rp)',
          hintText: 'Contoh: 450000',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          controller: _hargaAsliController,
          label: 'Harga asli / beli (opsional, Rp)',
          hintText: 'Mis. 600000 (untuk diskon)',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Jumlah tiket', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            gradient: AppColors.cardGradient,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$_jumlahTotal tiket',
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _jumlahTotal > 1
                        ? () => setState(() => _jumlahTotal--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: AppColors.primary,
                  ),
                  IconButton(
                    onPressed: () => setState(() => _jumlahTotal++),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: AppColors.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            gradient: AppColors.cardGradient,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
          ),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _satuan,
            onChanged: (v) => setState(() => _satuan = v),
            activeThumbColor: AppColors.primary,
            title: Text('Bisa beli satuan', style: AppTextStyles.label),
            subtitle: Text(
              'Matikan jika pembeli wajib mengambil semua tiket sekaligus.',
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep4Handover() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Apakah tiket terikat nama?', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            _ChoicePill(
              label: 'Tidak',
              selected: _terikatNama == 'tidak',
              onTap: () => setState(() => _terikatNama = 'tidak'),
            ),
            _ChoicePill(
              label: 'Ya',
              selected: _terikatNama == 'ya',
              onTap: () => setState(() => _terikatNama = 'ya'),
            ),
            _ChoicePill(
              label: 'Tidak tahu',
              selected: _terikatNama == 'tidak_tahu',
              onTap: () => setState(() => _terikatNama = 'tidak_tahu'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Serah terima tiket', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        if (_tipe == 'digital')
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: AppColors.cardGradient,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.outlineTeal),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Icon(
                    Icons.qr_code_2_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Transfer E-Ticket (otomatis untuk tiket digital)',
                    style: AppTextStyles.bodySmall,
                  ),
                ),
              ],
            ),
          )
        else ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              gradient: AppColors.cardGradient,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Column(
              children: [
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _serahTerimaFisik.contains('cod'),
                  activeColor: AppColors.primary,
                  checkColor: AppColors.onPrimary,
                  title: Text('COD (ketemuan langsung)',
                      style: AppTextStyles.bodySmall),
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _serahTerimaFisik.add('cod');
                      } else {
                        _serahTerimaFisik.remove('cod');
                      }
                    });
                  },
                ),
                const Divider(height: 1, color: AppColors.hairline),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _serahTerimaFisik.contains('ekspedisi'),
                  activeColor: AppColors.primary,
                  checkColor: AppColors.onPrimary,
                  title: Text('Ekspedisi / kurir',
                      style: AppTextStyles.bodySmall),
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _serahTerimaFisik.add('ekspedisi');
                      } else {
                        _serahTerimaFisik.remove('ekspedisi');
                      }
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _lokasiPenjualController,
            label: 'Kota lokasi penjual (untuk tiket fisik)',
            hintText: 'Contoh: Surabaya',
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          controller: _catatanController,
          label: 'Catatan tambahan (opsional)',
          hintText: 'Mis. Alasan jual / info COD',
        ),
      ],
    );
  }

  Widget _buildStep5PhotosAndWa() {
    final user = AuthScope.of(context).user;
    final hasNoWa = (user?.noWa ?? '').trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Foto bukti tiket (1–3 foto)', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Tutup bagian barcode / QR agar tidak disalahgunakan.',
          style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (var i = 0; i < _photos.length; i++)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Image.memory(
                      _photos[i].bytes,
                      width: 88,
                      height: 88,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => setState(() => _photos.removeAt(i)),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: AppColors.bg,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            if (_photos.length < 3)
              InkWell(
                onTap: _uploadingPhoto ? null : _addTicketPhoto,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.outlineTeal),
                  ),
                  child: _uploadingPhoto
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.add_photo_alternate_outlined,
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tambah',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: AppColors.cardGradient,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _izinkanWa,
                onChanged: (v) => setState(() => _izinkanWa = v),
                activeThumbColor: AppColors.primary,
                title: Text(
                  'Izinkan lanjut via WhatsApp',
                  style: AppTextStyles.label,
                ),
                subtitle: Text(
                  'Nomormu hanya terlihat oleh pembeli yang sudah memulai chat.',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary),
                ),
              ),
              if (_izinkanWa && !hasNoWa) ...[
                const SizedBox(height: AppSpacing.xs),
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const EditProfileScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Lengkapi nomor WhatsApp di Profil'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: AppColors.urgent,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _formatRupiah(int value) {
    final s = value.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
    return 'Rp $s';
  }

  Widget _buildPreview() {
    final customVenue = _customVenueController.text.trim();
    final venueName = _useCustomVenue
        ? (customVenue.isNotEmpty
            ? customVenue
            : (_isVoucher ? 'Online / Nasional' : '-'))
        : (_selectedVenue?.nama ??
            (_isVoucher ? 'Online / Nasional' : 'Lokasi Fleksibel'));
    final harga = int.tryParse(_hargaController.text.trim()) ?? 0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppElevation.floating,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              EventPoster(
                title: _selectedEvent?.nama ?? '',
                posterUrl: _selectedEvent?.posterUrl,
                categorySlug: _selectedEvent?.category.slug,
                width: 66,
                borderRadius: AppRadius.md,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedEvent?.nama ?? '-',
                      style: AppTextStyles.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$venueName • $_effectiveCity',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _selectedDate != null
                          ? (_isVoucher
                              ? 'Berlaku s/d ${_formatIndoDate(_selectedDate!)}'
                              : (_selectedTime != null
                                  ? _formatDateTime(_effectiveWaktuAcara)
                                  : '${_formatIndoDate(_selectedDate!)} • Bebas Jam'))
                          : (_isVoucher
                              ? 'Voucher Fleksibel (Berlaku 30 hari)'
                              : 'Tiket Fleksibel / Open Date (Berlaku 30 hari)'),
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.xl, color: AppColors.hairline),
          _PreviewRow(
            'Jenis / Tipe',
            '${_jenis == 'last_minute' ? 'Last-Minute' : 'Limited'} • ${_tipe == 'digital' ? 'Digital' : 'Fisik'}',
          ),
          if (_seksiController.text.trim().isNotEmpty)
            _PreviewRow(
              _isVoucher ? 'Nominal / Varian' : 'Kategori / Kursi',
              _seksiController.text.trim(),
            ),
          _PreviewRow(
            'Harga per tiket',
            _formatRupiah(harga),
            highlight: true,
          ),
          _PreviewRow(
            'Jumlah',
            '$_jumlahTotal tiket (${_satuan ? 'Bisa satuan' : 'Ambil semua'})',
          ),
          _PreviewRow(
            'Lanjut via WhatsApp',
            _izinkanWa ? 'Diizinkan' : 'Tidak aktif',
          ),
          _PreviewRow('Foto bukti', '${_photos.length} foto siap diunggah'),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $h:$min';
  }
}

class _UploadedPhoto {
  const _UploadedPhoto({required this.url, required this.bytes});
  final String url;
  final Uint8List bytes;
}

class _StepProgressBar extends StatelessWidget {
  const _StepProgressBar({
    required this.currentStep,
    required this.totalSteps,
  });

  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < totalSteps; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 5,
              decoration: BoxDecoration(
                color: i <= currentStep
                    ? AppColors.primary
                    : AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: selected ? null : AppColors.cardGradient,
          color: selected ? AppColors.primary.withValues(alpha: 0.12) : null,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: selected ? AppColors.outlineTeal : AppColors.hairline,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primary.withValues(alpha: 0.18)
                    : AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                icon,
                size: 20,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.label.copyWith(
                      color: selected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.primary : AppColors.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      backgroundColor: AppColors.surfaceHigh,
      selectedColor: AppColors.primary.withValues(alpha: 0.14),
      labelStyle: AppTextStyles.caption.copyWith(
        color: selected ? AppColors.primary : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected ? AppColors.outlineTeal : AppColors.hairline,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow(this.label, this.value, {this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.bodySmall.copyWith(
                color: highlight ? AppColors.primary : AppColors.textPrimary,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

