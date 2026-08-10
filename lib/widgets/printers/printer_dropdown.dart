import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../theme/app_colors.dart';
import 'printer_status.dart';

/// Picks a Windows printer for a given role.
///
/// The list comes from the operating system at runtime — no printer model
/// is hard-coded, so the shop's TVS T-650 Plus and TVS CHAMP RP STAR are
/// simply two entries among whatever else is installed, and swapping
/// either for a different make needs no code change.
///
/// Handles the three states that actually occur in a shop:
///
///  * **Nothing installed** — shows *"No compatible printer found."* with
///    a Refresh button, rather than an empty dropdown.
///  * **Chosen printer missing** — the stored name is kept and flagged,
///    rather than silently reset. A printer that is merely switched off
///    should not lose its configuration.
///  * **Enumeration unsupported** — explains why instead of looking
///    broken.
class PrinterDropdown extends StatelessWidget {
  final String label;
  final String? helperText;
  final IconData icon;

  /// Currently stored printer name, which may not be in [printers].
  final String? selectedPrinterName;

  final List<Printer> printers;
  final void Function(String? printerName) onSelected;
  final VoidCallback onRefresh;

  final bool isDiscovering;
  final bool canListPrinters;
  final String? errorMessage;

  const PrinterDropdown({
    super.key,
    required this.label,
    required this.selectedPrinterName,
    required this.printers,
    required this.onSelected,
    required this.onRefresh,
    this.helperText,
    this.icon = Icons.print_outlined,
    this.isDiscovering = false,
    this.canListPrinters = true,
    this.errorMessage,
  });

  bool get _selectedIsMissing {
    final name = selectedPrinterName?.trim();
    if (name == null || name.isEmpty) return false;
    return !printers.any(
      (p) => p.name.toLowerCase() == name.toLowerCase(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            PrinterStatusDot(
              isReady: selectedPrinterName != null && !_selectedIsMissing,
              isMissing: _selectedIsMissing,
              isUnset: selectedPrinterName == null,
            ),
          ],
        ),
        if (helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            helperText!,
            style: TextStyle(
              fontSize: 11.5,
              color: theme.colorScheme.onSurface.withValues(alpha: .55),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _buildSelector(context)),
            const SizedBox(width: 8),
            IconButton(
              onPressed: isDiscovering ? null : onRefresh,
              tooltip: 'Refresh printer list',
              icon: isDiscovering
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh, size: 18),
              style: IconButton.styleFrom(
                side: BorderSide(color: theme.colorScheme.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.all(13),
              ),
            ),
          ],
        ),
        if (_selectedIsMissing) ...[
          const SizedBox(height: 8),
          _Notice(
            color: AppColors.warning,
            icon: Icons.warning_amber_rounded,
            text: '"$selectedPrinterName" is not currently available. '
                'Check that it is switched on and connected, then '
                'refresh.',
          ),
        ],
        if (errorMessage != null) ...[
          const SizedBox(height: 8),
          _Notice(
            color: AppColors.danger,
            icon: Icons.error_outline,
            text: errorMessage!,
          ),
        ],
      ],
    );
  }

  Widget _buildSelector(BuildContext context) {
    if (!canListPrinters) {
      return const _Notice(
        color: AppColors.warning,
        icon: Icons.info_outline,
        text: 'Printer selection is not supported on this platform.',
      );
    }

    if (printers.isEmpty && !isDiscovering) {
      return const _Notice(
        color: AppColors.warning,
        icon: Icons.print_disabled_outlined,
        text: 'No compatible printer found. Install and switch on your '
            'printer, then press refresh.',
      );
    }

    // A stored-but-missing printer is added to the item list so the
    // dropdown can display it; Flutter requires the value to be present
    // among the items.
    final names = [
      for (final printer in printers) printer.name,
      if (_selectedIsMissing) selectedPrinterName!,
    ];

    return DropdownButtonFormField<String>(
      initialValue: selectedPrinterName,
      isExpanded: true,
      hint: const Text(
        'Select a printer…',
        style: TextStyle(fontSize: 13.5),
      ),
      icon: const Icon(Icons.keyboard_arrow_down, size: 20),
      style: TextStyle(
        fontSize: 13.5,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      items: [
        const DropdownMenuItem<String>(
          value: null,
          child: Text(
            'Not selected',
            style: TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic),
          ),
        ),
        for (final name in names)
          DropdownMenuItem<String>(
            value: name,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                if (printers.any((p) => p.name == name && p.isDefault))
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Text(
                      'default',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
      onChanged: onSelected,
    );
  }
}

class _Notice extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;

  const _Notice({
    required this.color,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11.5, height: 1.45, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
