import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

/// Search bar bergaya pil penuh serasi dengan HomeScreen:
/// tinggi 48, AppColors.cardGradient, hairline 1px, fokus berwarna biru-teal.
class AppSearchBar extends StatefulWidget {
  const AppSearchBar({
    super.key,
    this.onTap,
    this.controller,
    this.onSubmitted,
    this.onChanged,
    this.focusNode,
    this.suffixIcon,
    this.leading,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
    this.hintText = 'Cari artis, event, tempat…',
    this.autofocus = false,
    this.readOnly = false,
  });

  final VoidCallback? onTap;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final Widget? suffixIcon;
  final Widget? leading;
  final EdgeInsetsGeometry padding;
  final String hintText;
  final bool autofocus;
  final bool readOnly;

  @override
  State<AppSearchBar> createState() => _AppSearchBarState();
}

class _AppSearchBarState extends State<AppSearchBar> {
  FocusNode? _internalFocus;
  bool _focused = false;

  FocusNode get _effectiveFocus => widget.focusNode ?? _internalFocus!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _internalFocus = FocusNode();
    }
    _effectiveFocus.addListener(_onFocusChange);
    _focused = _effectiveFocus.hasFocus;
  }

  @override
  void didUpdateWidget(covariant AppSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocus)?.removeListener(_onFocusChange);
      if (widget.focusNode != null) {
        _internalFocus?.dispose();
        _internalFocus = null;
      } else {
        _internalFocus ??= FocusNode();
      }
      _effectiveFocus.addListener(_onFocusChange);
      _focused = _effectiveFocus.hasFocus;
    }
  }

  @override
  void dispose() {
    _effectiveFocus.removeListener(_onFocusChange);
    _internalFocus?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!mounted) return;
    final hasFocus = _effectiveFocus.hasFocus;
    if (hasFocus != _focused) {
      setState(() => _focused = hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.padding,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: AppTouchTarget.min,
        decoration: BoxDecoration(
          gradient: AppColors.cardGradient,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: _focused
                ? AppColors.primary.withAlpha(150)
                : AppColors.hairline,
            width: 1,
          ),
        ),
        child: TextField(
          controller: widget.controller,
          focusNode: _effectiveFocus,
          onTap: widget.onTap,
          onSubmitted: widget.onSubmitted,
          onChanged: widget.onChanged,
          autofocus: widget.autofocus,
          readOnly: widget.readOnly,
          textAlignVertical: TextAlignVertical.center,
          style: AppTextStyles.body,
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintMaxLines: 1,
            hintFadeDuration: Duration.zero,
            hintStyle:
                AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            prefixIcon: widget.leading ??
                Icon(
                  Icons.search_rounded,
                  color: _focused ? AppColors.primary : AppColors.textSecondary,
                  size: 20,
                ),
            suffixIcon: widget.suffixIcon,
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 12,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ),
    );
  }
}
