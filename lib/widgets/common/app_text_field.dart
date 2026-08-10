import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';

/// The standard form field.
///
/// Desktop-shaped: a label sits *above* the field rather than floating
/// inside it, which keeps rows in a multi-column form aligned and makes
/// a dense intake form scannable. Required fields carry a red asterisk
/// rather than a `*` glued into the label text.
class AppTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final String? prefixText;
  final bool isRequired;
  final bool enabled;
  final bool readOnly;
  final bool obscureText;
  final bool autofocus;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final void Function()? onEditingComplete;
  final FocusNode? focusNode;
  final String? initialValue;
  final TextCapitalization textCapitalization;
  final AutovalidateMode? autovalidateMode;

  const AppTextField({
    super.key,
    this.controller,
    this.label,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.prefixText,
    this.isRequired = false,
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.autofocus = false,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.focusNode,
    this.initialValue,
    this.textCapitalization = TextCapitalization.none,
    this.autovalidateMode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          _FieldLabel(text: label!, isRequired: isRequired),
          const SizedBox(height: 6),
        ],
        TextFormField(
          controller: controller,
          initialValue: initialValue,
          focusNode: focusNode,
          enabled: enabled,
          readOnly: readOnly,
          obscureText: obscureText,
          autofocus: autofocus,
          maxLines: obscureText ? 1 : maxLines,
          maxLength: maxLength,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          onEditingComplete: onEditingComplete,
          textCapitalization: textCapitalization,
          autovalidateMode: autovalidateMode,
          style: const TextStyle(fontSize: 13.5),
          decoration: InputDecoration(
            hintText: hintText,
            helperText: helperText,
            helperMaxLines: 2,
            errorText: errorText,
            errorMaxLines: 3,
            prefixIcon: prefixIcon == null
                ? null
                : IconTheme(
                    data: IconThemeData(
                      size: 18,
                      color: theme.colorScheme.onSurface.withValues(alpha: .5),
                    ),
                    child: prefixIcon!,
                  ),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 38, minHeight: 38),
            prefixText: prefixText,
            suffixIcon: suffixIcon,
            counterText: '',
            filled: true,
            fillColor: readOnly || !enabled
                ? theme.colorScheme.surfaceContainerHighest
                : null,
          ),
        ),
      ],
    );
  }
}

/// A read-only field that displays a system-generated value.
///
/// Used for the internal mobile ID and the bill number: both must be
/// visible on the form and both must be impossible to type into. Styling
/// it distinctly — monospaced, tinted, with a lock icon — makes "the app
/// decides this" obvious without a paragraph of help text.
class AppGeneratedField extends StatelessWidget {
  final String label;
  final String value;
  final String? helperText;
  final IconData icon;

  const AppGeneratedField({
    super.key,
    required this.label,
    required this.value,
    this.helperText,
    this.icon = Icons.lock_outline,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _FieldLabel(text: label, isRequired: false),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: .06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: primary.withValues(alpha: .28)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: primary),
              const SizedBox(width: 10),
              Expanded(
                child: SelectableText(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 5),
          Text(
            helperText!,
            style: TextStyle(
              fontSize: 11.5,
              color: theme.colorScheme.onSurface.withValues(alpha: .55),
            ),
          ),
        ],
      ],
    );
  }
}

/// The search box used above every table in the app.
class AppSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hintText;
  final void Function(String)? onChanged;
  final void Function()? onClear;
  final FocusNode? focusNode;
  final bool autofocus;
  final double? width;

  const AppSearchField({
    super.key,
    this.controller,
    this.hintText = 'Search…',
    this.onChanged,
    this.onClear,
    this.focusNode,
    this.autofocus = false,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = controller?.text.isNotEmpty ?? false;

    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search, size: 18),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 38, minHeight: 38),
          suffixIcon: hasText
              ? IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  tooltip: 'Clear',
                  onPressed: () {
                    controller?.clear();
                    onChanged?.call('');
                    onClear?.call();
                  },
                )
              : null,
        ),
      ),
    );
  }
}

/// Label + required marker, shared by the field widgets above.
class _FieldLabel extends StatelessWidget {
  final String text;
  final bool isRequired;

  const _FieldLabel({required this.text, required this.isRequired});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RichText(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface.withValues(alpha: .75),
        ),
        children: [
          if (isRequired)
            const TextSpan(
              text: ' *',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}
