import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../models/printer_settings.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/qr/qr_label_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_dropdown.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/mobile/qr_preview.dart';
import '../../widgets/printers/printer_dropdown.dart';
import '../../widgets/printers/test_print_button.dart';

/// Printer selection and paper configuration.
///
/// Both printers are chosen from whatever Windows reports as installed —
/// nothing is hard-coded to the shop's TVS T-650 Plus or CHAMP RP STAR,
/// so replacing either is a dropdown change.
///
/// The label section carries a to-scale preview of a sample sticker,
/// because label geometry is the thing most likely to be set wrong and
/// the cheapest to verify visually.
class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() =>
      _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  /// A stand-in handset for the label preview. Uses an obviously fake ID
  /// so it can never be mistaken for real stock.
  static final Mobile _sample = Mobile(
    internalId: 'MOB-000127',
    imei1: '123456789012345',
    brand: 'iPhone',
    model: '13',
    variant: '128 GB',
    color: 'Blue',
    purchasePrice: 25000,
    sellingPrice: 29500,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PrinterProvider>().refreshPrinters();
    });
  }

  @override
  Widget build(BuildContext context) {
    final printer = context.watch<PrinterProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Printer Settings'),
        actions: [
          AppButton.secondary(
            text: 'Refresh Printers',
            icon: Icons.refresh,
            size: AppButtonSize.small,
            isLoading: printer.isDiscovering,
            onPressed: printer.refreshPrinters,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _discoveryStatus(printer),
              const SizedBox(height: 16),
              _qrPrinterSection(printer),
              const SizedBox(height: 16),
              _thermalPrinterSection(printer),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _discoveryStatus(PrinterProvider printer) {
    final theme = Theme.of(context);

    if (!printer.canListPrinters) {
      return _banner(
        AppColors.warning,
        Icons.info_outline,
        'This platform cannot list installed printers. Printing will '
        'use the system print dialog instead.',
      );
    }

    if (printer.foundNoPrinters) {
      return _banner(
        AppColors.warning,
        Icons.print_disabled_outlined,
        'No compatible printer found. Install your label and receipt '
        'printers in Windows, switch them on, then press Refresh '
        'Printers.',
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            Icons.print_outlined,
            size: 16,
            color: theme.colorScheme.onSurface.withValues(alpha: .55),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              printer.isDiscovering
                  ? 'Looking for printers…'
                  : '${printer.printers.length} printer'
                      '${printer.printers.length == 1 ? '' : 's'} '
                      'found on this computer.',
              style: TextStyle(
                fontSize: 12.5,
                color:
                    theme.colorScheme.onSurface.withValues(alpha: .7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _banner(Color color, IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: .3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 12.5, height: 1.5),
              ),
            ),
          ],
        ),
      );

  // ─── QR / label printer ─────────────────────────────────────

  Widget _qrPrinterSection(PrinterProvider printer) {
    final settings = printer.settings;
    final labelService = QrLabelService();
    final qrMm = labelService.qrSizeMm(
      settings,
      withDeviceInfo: settings.labelShowDeviceInfo,
    );

    return SectionCard(
      title: 'QR / Label Printer',
      subtitle: 'Prints the stickers attached to each handset',
      icon: Icons.qr_code_2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrinterDropdown(
            label: 'Label printer',
            helperText: 'Choose the printer loaded with label stock.',
            icon: Icons.qr_code_2,
            selectedPrinterName: settings.qrPrinterName,
            printers: printer.printers,
            isDiscovering: printer.isDiscovering,
            canListPrinters: printer.canListPrinters,
            errorMessage: printer.lastError,
            onSelected: printer.selectQrPrinter,
            onRefresh: printer.refreshPrinters,
          ),
          const SizedBox(height: 22),
          const Divider(height: 1),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > 640;
              final controls = _labelControls(printer, settings, qrMm);
              final preview = Center(
                child: QrLabelPreview(
                  mobile: _sample,
                  settings: settings,
                  displayWidth: 230,
                ),
              );

              if (!isWide) {
                return Column(
                  children: [
                    controls,
                    const SizedBox(height: 20),
                    preview,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: controls),
                  const SizedBox(width: 24),
                  preview,
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          TestPrintButton(
            label: 'Test Print a Label',
            enabled: settings.hasQrPrinter,
            disabledReason: 'Select a label printer first',
            onTest: printer.testQrPrint,
          ),
        ],
      ),
    );
  }

  Widget _labelControls(
    PrinterProvider printer,
    PrinterSettings settings,
    double qrMm,
  ) {
    final theme = Theme.of(context);
    // Matches the current size to a preset, so the dropdown shows the
    // right entry rather than blank after a manual change.
    final matchedPreset = LabelPreset.all.firstWhere(
      (p) =>
          p.widthMm == settings.labelWidthMm &&
          p.heightMm == settings.labelHeightMm,
      orElse: () => LabelPreset(
        'Custom (${settings.labelWidthMm.toStringAsFixed(0)} × '
        '${settings.labelHeightMm.toStringAsFixed(0)} mm)',
        settings.labelWidthMm,
        settings.labelHeightMm,
      ),
    );

    final presets = [
      ...LabelPreset.all,
      if (!LabelPreset.all.any((p) =>
          p.widthMm == settings.labelWidthMm &&
          p.heightMm == settings.labelHeightMm))
        matchedPreset,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdown<LabelPreset>(
          label: 'Label size',
          value: matchedPreset,
          items: presets,
          itemLabel: (p) => p.label,
          prefixIcon: Icons.crop_free,
          onChanged: (preset) {
            if (preset != null) {
              printer.setLabelSize(preset.widthMm, preset.heightMm);
            }
          },
          helperText: 'Match this to the label roll loaded in the '
              'printer.',
        ),
        const SizedBox(height: 16),
        Text(
          'Label margin: ${settings.labelMarginMm.toStringAsFixed(1)} mm',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface.withValues(alpha: .75),
          ),
        ),
        Slider(
          value: settings.labelMarginMm.clamp(0, 5),
          min: 0,
          max: 5,
          divisions: 10,
          label: '${settings.labelMarginMm.toStringAsFixed(1)} mm',
          onChanged: printer.setLabelMargin,
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          value: settings.labelShowDeviceInfo,
          onChanged: printer.setLabelShowDeviceInfo,
          title: const Text(
            'Print device details under the QR',
            style: TextStyle(fontSize: 12.5),
          ),
          subtitle: const Text(
            'Brand, model, variant and colour',
            style: TextStyle(fontSize: 11),
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        SwitchListTile(
          value: settings.labelShowPrice,
          onChanged: printer.setLabelShowPrice,
          title: const Text(
            'Print the selling price on the sticker',
            style: TextStyle(fontSize: 12.5),
          ),
          subtitle: const Text(
            'Off by default — many shops prefer no price on the handset',
            style: TextStyle(fontSize: 11),
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: (qrMm >= QrLabelService.minReliableQrMm
                    ? AppColors.success
                    : AppColors.warning)
                .withValues(alpha: .08),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            children: [
              Icon(
                qrMm >= QrLabelService.minReliableQrMm
                    ? Icons.check_circle_outline
                    : Icons.warning_amber_rounded,
                size: 15,
                color: qrMm >= QrLabelService.minReliableQrMm
                    ? AppColors.success
                    : AppColors.warning,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  qrMm >= QrLabelService.minReliableQrMm
                      ? 'QR will print at ${qrMm.toStringAsFixed(1)} mm — '
                          'large enough to scan reliably.'
                      : 'QR would print at only '
                          '${qrMm.toStringAsFixed(1)} mm. Use a larger '
                          'label or turn off the device details line.',
                  style: const TextStyle(fontSize: 11.5, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── Thermal printer ────────────────────────────────────────

  Widget _thermalPrinterSection(PrinterProvider printer) {
    final settings = printer.settings;
    final shop = context.watch<SettingsProvider>().shop;

    return SectionCard(
      title: 'Thermal Bill Printer',
      subtitle: 'Prints the customer receipt on roll paper',
      icon: Icons.receipt_long_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrinterDropdown(
            label: 'Receipt printer',
            helperText: 'Choose your 80mm (3-inch) thermal printer.',
            icon: Icons.receipt_long_outlined,
            selectedPrinterName: settings.thermalPrinterName,
            printers: printer.printers,
            isDiscovering: printer.isDiscovering,
            canListPrinters: printer.canListPrinters,
            onSelected: printer.selectThermalPrinter,
            onRefresh: printer.refreshPrinters,
          ),
          const SizedBox(height: 22),
          const Divider(height: 1),
          const SizedBox(height: 18),
          AppDropdown<double>(
            label: 'Paper width',
            value: settings.thermalWidthMm,
            items: const [58.0, 80.0],
            itemLabel: (w) => w == 80
                ? '80 mm (3 inch)'
                : '58 mm (2 inch)',
            prefixIcon: Icons.straighten,
            onChanged: (w) {
              if (w != null) printer.setThermalWidth(w);
            },
            helperText: 'Must match the roll loaded in the printer, or '
                'receipts will print cut off or too narrow.',
          ),
          const SizedBox(height: 20),
          TestPrintButton(
            label: 'Test Print a Receipt',
            enabled: settings.hasThermalPrinter,
            disabledReason: 'Select a receipt printer first',
            onTest: () => printer.testThermalPrint(shop),
          ),
          const SizedBox(height: 16),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.info.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 15,
                  color: AppColors.info,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'The test print includes a full-width bar. If its '
                    'right edge is cut off, the paper width above does '
                    'not match the roll actually loaded.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: .68),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
