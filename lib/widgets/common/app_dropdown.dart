import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// A labelled dropdown matching [AppTextField]'s layout.
class AppDropdown<T> extends StatelessWidget {
  final String? label;
  final T? value;
  final List<T> items;
  final String Function(T) itemLabel;
  final void Function(T?)? onChanged;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final IconData? prefixIcon;
  final bool isRequired;
  final bool enabled;

  /// Adds a "no selection" entry at the top, for optional filters.
  final bool includeNull;
  final String nullLabel;

  const AppDropdown({
    super.key,
    this.label,
    required this.value,
    required this.items,
    required this.itemLabel,
    this.onChanged,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.isRequired = false,
    this.enabled = true,
    this.includeNull = false,
    this.nullLabel = 'All',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          RichText(
            text: TextSpan(
              text: label,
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
          ),
          const SizedBox(height: 6),
        ],
        DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          style: TextStyle(
            fontSize: 13.5,
            color: theme.colorScheme.onSurface,
          ),
          icon: const Icon(Icons.keyboard_arrow_down, size: 20),
          decoration: InputDecoration(
            hintText: hintText,
            helperText: helperText,
            errorText: errorText,
            prefixIcon:
                prefixIcon == null ? null : Icon(prefixIcon, size: 18),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 38, minHeight: 38),
          ),
          items: [
            if (includeNull)
              DropdownMenuItem<T>(
                value: null,
                child: Text(
                  nullLabel,
                  style: const TextStyle(fontSize: 13.5),
                ),
              ),
            for (final item in items)
              DropdownMenuItem<T>(
                value: item,
                child: Text(
                  itemLabel(item),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5),
                ),
              ),
          ],
          onChanged: enabled ? onChanged : null,
        ),
      ],
    );
  }
}

/// A dropdown that also accepts free text, for fields with common values
/// but an open set — brand, colour, storage variant.
///
/// A shop mostly sells the same fifteen brands, so suggesting them keeps
/// the data clean; but it must still be possible to take in a phone from
/// a brand nobody has heard of.
class AppComboField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final List<String> suggestions;
  final String? hintText;
  final bool isRequired;
  final IconData? prefixIcon;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;

  const AppComboField({
    super.key,
    required this.label,
    required this.controller,
    required this.suggestions,
    this.hintText,
    this.isRequired = false,
    this.prefixIcon,
    this.validator,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        RichText(
          text: TextSpan(
            text: label,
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
        ),
        const SizedBox(height: 6),
        RawAutocomplete<String>(
          textEditingController: controller,
          focusNode: FocusNode(),
          optionsBuilder: (value) {
            final query = value.text.trim().toLowerCase();
            if (query.isEmpty) return suggestions.take(8);
            return suggestions
                .where((s) => s.toLowerCase().contains(query))
                .take(8);
          },
          fieldViewBuilder:
              (context, textController, focusNode, onFieldSubmitted) =>
                  TextFormField(
            controller: textController,
            focusNode: focusNode,
            validator: validator,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 13.5),
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: hintText,
              prefixIcon:
                  prefixIcon == null ? null : Icon(prefixIcon, size: 18),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 38, minHeight: 38),
            ),
          ),
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220, maxWidth: 320),
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: options.length,
                  itemBuilder: (_, i) {
                    final option = options.elementAt(i);
                    return ListTile(
                      dense: true,
                      title: Text(
                        option,
                        style: const TextStyle(fontSize: 13),
                      ),
                      onTap: () => onSelected(option),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
