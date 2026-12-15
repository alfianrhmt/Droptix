import 'package:flutter/material.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/network/api_error.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// Layar daftar akun baru dengan kotak persetujuan syarat wajib.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _usernameCtrl = TextEditingController();
  final _namaCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _waCtrl = TextEditingController();
  final _kotaCtrl = TextEditingController();

  final _scrollController = ScrollController();
  double _scrollOffset = 0;

  bool _setujuSyarat = false;
  String? _generalError;
  Map<String, String> _fieldErrors = const {};
  bool _submitting = false;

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
    _usernameCtrl.dispose();
    _namaCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _waCtrl.dispose();
    _kotaCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _usernameCtrl.text.trim().toLowerCase();
    final nama = _namaCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final noWa = _waCtrl.text.trim();
    final kota = _kotaCtrl.text.trim();

    final localErrors = <String, String>{};
    if (username.length < 3) {
      localErrors['username'] = 'Username minimal 3 karakter.';
    } else if (!RegExp(r'^[a-z0-9._]+$').hasMatch(username)) {
      localErrors['username'] =
          'Username hanya boleh huruf kecil, angka, titik, dan garis bawah.';
    }
    if (nama.length < 2) {
      localErrors['nama'] = 'Nama lengkap minimal 2 karakter.';
    }
    if (email.isEmpty || !email.contains('@')) {
      localErrors['email'] = 'Masukkan email yang valid.';
    }
    if (password.length < 8) {
      localErrors['password'] = 'Password minimal 8 karakter.';
    }
    if (!_setujuSyarat) {
      localErrors['setuju_syarat'] =
          'Kamu wajib menyetujui Syarat Penggunaan & Kebijakan Privasi.';
    }

    if (localErrors.isNotEmpty) {
      setState(() {
        _fieldErrors = localErrors;
        _generalError = null;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _fieldErrors = const {};
      _generalError = null;
    });

    try {
      await AuthScope.of(context).register(
        username: username,
        nama: nama,
        email: email,
        password: password,
        setujuSyarat: _setujuSyarat,
        noWa: noWa.isEmpty ? null : noWa,
        kota: kota.isEmpty ? null : kota,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = e.fieldErrors;
        _generalError = e.fieldErrors.isEmpty ? e.message : null;
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final termsError = _fieldErrors['setuju_syarat'];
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
                          'Daftar',
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    AppSpacing.md,
                    AppSpacing.screenH,
                    AppSpacing.xl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Buat akun Droptix',
                        style: AppTextStyles.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Isi data dirimu untuk mulai jual beli tiket.',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      if (_generalError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.urgent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: AppColors.urgent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: AppColors.urgent,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  _generalError!,
                                  style: AppTextStyles.bodySmall
                                      .copyWith(color: AppColors.urgent),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      AppTextField(
                        label: 'Username',
                        controller: _usernameCtrl,
                        hintText: 'rakapratama',
                        prefixText: '@',
                        textInputAction: TextInputAction.next,
                        errorText: _fieldErrors['username'],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        label: 'Nama lengkap',
                        controller: _namaCtrl,
                        hintText: 'Contoh: Raka Pratama',
                        textInputAction: TextInputAction.next,
                        errorText: _fieldErrors['nama'],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        label: 'Email',
                        controller: _emailCtrl,
                        hintText: 'nama@email.com',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        errorText: _fieldErrors['email'],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        label: 'Password',
                        controller: _passwordCtrl,
                        hintText: 'Minimal 8 karakter',
                        obscureText: true,
                        textInputAction: TextInputAction.next,
                        errorText: _fieldErrors['password'],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        label: 'No. WhatsApp (opsional)',
                        controller: _waCtrl,
                        hintText: '081234567890',
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        errorText: _fieldErrors['no_wa'],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        label: 'Kota (opsional)',
                        controller: _kotaCtrl,
                        hintText: 'Contoh: Surabaya',
                        textInputAction: TextInputAction.done,
                        errorText: _fieldErrors['kota'],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          gradient: AppColors.cardGradient,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                            color: termsError != null
                                ? AppColors.urgent.withValues(alpha: 0.45)
                                : AppColors.hairline,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: () =>
                              setState(() => _setujuSyarat = !_setujuSyarat),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Checkbox(
                                value: _setujuSyarat,
                                activeColor: AppColors.primary,
                                checkColor: AppColors.onPrimary,
                                onChanged: (v) =>
                                    setState(() => _setujuSyarat = v ?? false),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: Text(
                                    'Saya menyetujui Syarat Penggunaan dan Kebijakan Privasi Droptix.',
                                    style: AppTextStyles.bodySmall
                                        .copyWith(color: AppColors.textPrimary),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (termsError != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Padding(
                          padding: const EdgeInsets.only(left: AppSpacing.xs),
                          child: Text(
                            termsError,
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.urgent),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      PrimaryButton(
                        label: 'Daftar',
                        isLoading: _submitting,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

