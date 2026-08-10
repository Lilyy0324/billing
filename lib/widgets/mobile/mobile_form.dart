import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/mobile.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../common/app_dropdown.dart';
import '../common/app_text_field.dart';
import '../common/empty_state.dart';
import 'imei_field.dart';
import 'price_fields.dart';

/// The intake form for one handset, shared by Add and Edit.
///
/// Only seven fields are required — IMEI 1, brand, model, variant,
/// colour, and the two prices. Everything else (battery, condition,
/// accessories, warranty, source, notes, photo) is optional and tucked
/// into collapsed sections, so the common case of "phone in, sticker on,
/// back to the counter" stays fast, while a shop that grades every part
/// can still record all of it.
///
/// The internal ID is displayed by the parent screen, not here: Add shows
/// a preview of the ID about to be allocated, Edit shows the real one,
/// and neither is editable.
class MobileForm extends StatefulWidget {
  /// Existing handset when editing; `null` when adding.
  final Mobile? initial;

  /// Resolves the handset already holding an IMEI, for duplicate warnings.
  final Mobile? Function(String imei)? findImeiOwner;

  final void Function(Mobile owner)? onDuplicateTapped;

  /// Brand suggestions drawn from existing stock.
  final List<String> brandSuggestions;

  /// Notifies the parent that something changed, so it can enable Save.
  final VoidCallback? onChanged;

  const MobileForm({
    super.key,
    this.initial,
    this.findImeiOwner,
    this.onDuplicateTapped,
    this.brandSuggestions = const [],
    this.onChanged,
  });

  @override
  State<MobileForm> createState() => MobileFormState();
}

class MobileFormState extends State<MobileForm> {
  final _formKey = GlobalKey<FormState>();

  // Required
  final _imei1 = TextEditingController();
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _variant = TextEditingController();
  final _color = TextEditingController();
  final _purchasePrice = TextEditingController();
  final _sellingPrice = TextEditingController();

  // Optional
  final _imei2 = TextEditingController();
  final _ram = TextEditingController();
  final _batteryHealth = TextEditingController();
  final _serialNumber = TextEditingController();
  final _warranty = TextEditingController();
  final _sellerSource = TextEditingController();
  final _notes = TextEditingController();
  final _accessoriesNote = TextEditingController();

  // Condition — all optional, all free-choice from the grade list.
  final Map<String, String?> _condition = {};

  final Set<String> _accessories = {};
  DateTime _purchaseDate = DateTime.now();
  String? _imagePath;

  bool _showOptionalDetails = false;
  bool _showCondition = false;

  static const List<String> _commonBrands = [
    'Apple', 'Samsung', 'Xiaomi', 'Redmi', 'realme', 'OnePlus', 'Oppo',
    'Vivo', 'Poco', 'Motorola', 'Nothing', 'Google', 'iQOO', 'Infinix',
    'Tecno', 'Honor', 'Nokia', 'Asus', 'Lava', 'Micromax',
  ];

  static const List<String> _commonVariants = [
    '32 GB', '64 GB', '128 GB', '256 GB', '512 GB', '1 TB',
  ];

  static const List<String> _commonRam = [
    '2 GB', '3 GB', '4 GB', '6 GB', '8 GB', '12 GB', '16 GB',
  ];

  static const List<String> _conditionFields = [
    'Overall',
    'Display',
    'Body / Frame',
    'Back Panel',
    'Camera',
    'Speaker',
    'Microphone',
    'Charging Port',
    'Buttons',
    'Face / Touch ID',
    'Network / SIM',
    'Wi-Fi / Bluetooth',
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) _populateFrom(initial);
  }

  void _populateFrom(Mobile mobile) {
    _imei1.text = mobile.imei1;
    _imei2.text = mobile.imei2 ?? '';
    _brand.text = mobile.brand;
    _model.text = mobile.model;
    _variant.text = mobile.variant;
    _color.text = mobile.color;
    _ram.text = mobile.ram ?? '';
    _batteryHealth.text = mobile.batteryHealth?.toString() ?? '';
    _serialNumber.text = mobile.serialNumber ?? '';
    _warranty.text = mobile.warranty ?? '';
    _sellerSource.text = mobile.sellerSource ?? '';
    _notes.text = mobile.notes ?? '';
    _accessoriesNote.text = mobile.accessoriesNote ?? '';
    _purchasePrice.text = mobile.purchasePrice.toStringAsFixed(0);
    _sellingPrice.text = mobile.sellingPrice.toStringAsFixed(0);
    _purchaseDate = mobile.purchaseDate;
    _imagePath = mobile.imagePath;
    _accessories
      ..clear()
      ..addAll(mobile.accessories);

    final condition = mobile.condition;
    _condition
      ..clear()
      ..addAll({
        'Overall': condition.overall,
        'Display': condition.display,
        'Body / Frame': condition.body,
        'Back Panel': condition.backPanel,
        'Camera': condition.camera,
        'Speaker': condition.speaker,
        'Microphone': condition.microphone,
        'Charging Port': condition.chargingPort,
        'Buttons': condition.buttons,
        'Face / Touch ID': condition.biometrics,
        'Network / SIM': condition.network,
        'Wi-Fi / Bluetooth': condition.wireless,
      });

    // Open the optional sections when editing a handset that already has
    // data in them, so nothing recorded is hidden behind a collapsed
    // header.
    _showOptionalDetails = mobile.ram != null ||
        mobile.batteryHealth != null ||
        mobile.serialNumber != null ||
        mobile.warranty != null ||
        mobile.sellerSource != null ||
        mobile.notes != null ||
        mobile.accessories.isNotEmpty;
    _showCondition = condition.isNotEmpty;
  }

  @override
  void dispose() {
    for (final controller in [
      _imei1, _imei2, _brand, _model, _variant, _color, _ram,
      _batteryHealth, _serialNumber, _warranty, _sellerSource, _notes,
      _accessoriesNote, _purchasePrice, _sellingPrice,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  // ─── Public API for the parent screen ───────────────────────

  /// Runs validation and shows field errors.
  bool validate() => _formKey.currentState?.validate() ?? false;

  /// Builds a [Mobile] from the current field values.
  ///
  /// When adding, `internalId` is a placeholder — the provider allocates
  /// the real one on save, so the user can never influence it.
  Mobile buildMobile() {
    String? optional(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();

    final existing = widget.initial;

    return Mobile(
      internalId: existing?.internalId ?? '',
      imei1: _imei1.text.trim(),
      imei2: optional(_imei2),
      brand: _brand.text.trim(),
      model: _model.text.trim(),
      variant: _variant.text.trim(),
      color: _color.text.trim(),
      ram: optional(_ram),
      batteryHealth: _batteryHealth.text.trim().isEmpty
          ? null
          : int.tryParse(_batteryHealth.text.trim().replaceAll('%', '')),
      condition: MobileCondition(
        overall: _condition['Overall'],
        display: _condition['Display'],
        body: _condition['Body / Frame'],
        backPanel: _condition['Back Panel'],
        camera: _condition['Camera'],
        speaker: _condition['Speaker'],
        microphone: _condition['Microphone'],
        chargingPort: _condition['Charging Port'],
        buttons: _condition['Buttons'],
        biometrics: _condition['Face / Touch ID'],
        network: _condition['Network / SIM'],
        wireless: _condition['Wi-Fi / Bluetooth'],
      ),
      accessories: _accessories.toList(),
      accessoriesNote: optional(_accessoriesNote),
      serialNumber: optional(_serialNumber),
      warranty: optional(_warranty),
      sellerSource: optional(_sellerSource),
      notes: optional(_notes),
      imagePath: _imagePath,
      purchasePrice: Formatters.parseMoney(_purchasePrice.text),
      sellingPrice: Formatters.parseMoney(_sellingPrice.text),
      purchaseDate: _purchaseDate,
      soldDate: existing?.soldDate,
      soldPrice: existing?.soldPrice,
      billNumber: existing?.billNumber,
      status: existing?.status ?? MobileStatus.inStock,
      reservedFor: existing?.reservedFor,
      createdAt: existing?.createdAt,
    );
  }

  /// True when the user has typed anything, so the parent can warn before
  /// discarding an in-progress intake.
  bool get isDirty {
    if (widget.initial != null) return true;
    return [
      _imei1, _imei2, _brand, _model, _variant, _color, _ram,
      _batteryHealth, _serialNumber, _warranty, _sellerSource, _notes,
      _purchasePrice, _sellingPrice,
    ].any((c) => c.text.trim().isNotEmpty) ||
        _accessories.isNotEmpty ||
        _imagePath != null;
  }

  void _notify() => widget.onChanged?.call();

  // ─── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _deviceSection(),
          const SizedBox(height: 16),
          _pricingSection(),
          const SizedBox(height: 16),
          _optionalSection(),
          const SizedBox(height: 16),
          _conditionSection(),
        ],
      ),
    );
  }

  Widget _deviceSection() => SectionCard(
        title: 'Device Details',
        subtitle: 'IMEI 1 and the four device fields are required',
        icon: Icons.smartphone_outlined,
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ImeiField(
                    controller: _imei1,
                    label: 'IMEI 1',
                    isRequired: true,
                    findOwner: widget.findImeiOwner,
                    onDuplicateTapped: widget.onDuplicateTapped,
                    onChanged: (_) => _notify(),
                    helperText: 'Dial *#06# on the handset to display it',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ImeiField(
                    controller: _imei2,
                    label: 'IMEI 2',
                    isRequired: false,
                    findOwner: widget.findImeiOwner,
                    onDuplicateTapped: widget.onDuplicateTapped,
                    onChanged: (_) => _notify(),
                    helperText: 'Leave blank for single-SIM devices',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppComboField(
                    label: 'Brand',
                    controller: _brand,
                    isRequired: true,
                    hintText: 'e.g. Apple',
                    prefixIcon: Icons.business_outlined,
                    suggestions: {
                      ...widget.brandSuggestions,
                      ..._commonBrands,
                    }.toList(),
                    validator: (v) => Validators.required(v, 'Brand'),
                    onChanged: (_) => _notify(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: AppTextField(
                    controller: _model,
                    label: 'Model',
                    isRequired: true,
                    hintText: 'e.g. iPhone 13',
                    prefixIcon: const Icon(Icons.phone_iphone),
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => Validators.required(v, 'Model'),
                    onChanged: (_) => _notify(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppComboField(
                    label: 'Variant / Storage',
                    controller: _variant,
                    isRequired: true,
                    hintText: 'e.g. 128 GB',
                    prefixIcon: Icons.sd_storage_outlined,
                    suggestions: _commonVariants,
                    validator: (v) => Validators.required(v, 'Variant'),
                    onChanged: (_) => _notify(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: AppTextField(
                    controller: _color,
                    label: 'Colour',
                    isRequired: true,
                    hintText: 'e.g. Midnight Blue',
                    prefixIcon: const Icon(Icons.palette_outlined),
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => Validators.required(v, 'Colour'),
                    onChanged: (_) => _notify(),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _pricingSection() => SectionCard(
        title: 'Pricing & Purchase',
        subtitle: 'Profit is calculated automatically',
        icon: Icons.payments_outlined,
        child: Column(
          children: [
            PriceFields(
              purchaseController: _purchasePrice,
              sellingController: _sellingPrice,
              onChanged: () => setState(_notify),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _purchaseDateField()),
                const SizedBox(width: 16),
                Expanded(
                  child: AppTextField(
                    controller: _sellerSource,
                    label: 'Seller / Source',
                    hintText: 'Optional — who it was bought from',
                    prefixIcon: const Icon(Icons.person_outline),
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => _notify(),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _purchaseDateField() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Purchase Date',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface.withValues(alpha: .75),
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _pickPurchaseDate,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
              prefixIconConstraints:
                  BoxConstraints(minWidth: 38, minHeight: 38),
            ),
            child: Text(
              AppDateUtils.formatDate(_purchaseDate),
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickPurchaseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2015),
      // A handset cannot have been acquired in the future.
      lastDate: DateTime.now(),
      helpText: 'Purchase date',
    );
    if (picked != null) {
      setState(() => _purchaseDate = picked);
      _notify();
    }
  }

  Widget _optionalSection() => _CollapsibleSection(
        title: 'Additional Details',
        subtitle: 'Battery, RAM, accessories, warranty, notes — all optional',
        icon: Icons.tune,
        isExpanded: _showOptionalDetails,
        onToggle: () =>
            setState(() => _showOptionalDetails = !_showOptionalDetails),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppComboField(
                    label: 'RAM',
                    controller: _ram,
                    hintText: 'Optional',
                    prefixIcon: Icons.memory_outlined,
                    suggestions: _commonRam,
                    onChanged: (_) => _notify(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: AppTextField(
                    controller: _batteryHealth,
                    label: 'Battery Health',
                    hintText: 'Optional — e.g. 89',
                    prefixText: '',
                    suffixIcon: const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Icon(Icons.percent, size: 15),
                    ),
                    prefixIcon: const Icon(Icons.battery_std_outlined),
                    keyboardType: TextInputType.number,
                    maxLength: 3,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    validator: Validators.batteryHealth,
                    helperText: 'Leave blank if not known',
                    onChanged: (_) => _notify(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: AppTextField(
                    controller: _serialNumber,
                    label: 'Serial Number',
                    hintText: 'Optional',
                    prefixIcon: const Icon(Icons.numbers),
                    onChanged: (_) => _notify(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _accessoriesField(),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _warranty,
                    label: 'Warranty',
                    hintText: 'Optional — e.g. Shop warranty 3 months',
                    prefixIcon: const Icon(Icons.verified_outlined),
                    onChanged: (_) => _notify(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: AppTextField(
                    controller: _accessoriesNote,
                    label: 'Accessories Note',
                    hintText: 'Optional — anything else included',
                    prefixIcon: const Icon(Icons.note_add_outlined),
                    onChanged: (_) => _notify(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _notes,
              label: 'Notes',
              hintText: 'Optional — anything worth remembering '
                  'about this handset',
              maxLines: 3,
              onChanged: (_) => _notify(),
            ),
            if (_imagePath != null) ...[
              const SizedBox(height: 16),
              _photoPreview(),
            ],
          ],
        ),
      );

  Widget _accessoriesField() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Accessories Included',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface.withValues(alpha: .75),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final accessory in AppConstants.accessoryOptions)
              FilterChip(
                label: Text(accessory),
                selected: _accessories.contains(accessory),
                showCheckmark: true,
                labelStyle: const TextStyle(fontSize: 12),
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _accessories.add(accessory);
                    } else {
                      _accessories.remove(accessory);
                    }
                  });
                  _notify();
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _photoPreview() {
    final theme = Theme.of(context);
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            File(_imagePath!),
            width: 78,
            height: 78,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 78,
              height: 78,
              color: theme.colorScheme.surfaceContainerHighest,
              child: const Icon(Icons.broken_image_outlined, size: 22),
            ),
          ),
        ),
        const SizedBox(width: 12),
        TextButton.icon(
          onPressed: () {
            setState(() => _imagePath = null);
            _notify();
          },
          icon: const Icon(Icons.close, size: 15),
          label: const Text('Remove photo'),
        ),
      ],
    );
  }

  Widget _conditionSection() => _CollapsibleSection(
        title: 'Condition Assessment',
        subtitle: 'Entirely optional — grade only the parts you check',
        icon: Icons.checklist_rtl_outlined,
        isExpanded: _showCondition,
        onToggle: () => setState(() => _showCondition = !_showCondition),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      size: 15, color: AppColors.info),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Leave any of these blank. The handset saves '
                      'without them.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: .7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                // Three columns on a wide window, two when the form is
                // squeezed into a narrower pane.
                final columns = constraints.maxWidth > 760 ? 3 : 2;
                final itemWidth =
                    (constraints.maxWidth - (columns - 1) * 16) / columns;

                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final field in _conditionFields)
                      SizedBox(
                        width: itemWidth,
                        child: AppDropdown<String>(
                          label: field,
                          value: _condition[field],
                          items: AppConstants.conditionGrades,
                          itemLabel: (g) => g,
                          includeNull: true,
                          nullLabel: 'Not assessed',
                          hintText: 'Not assessed',
                          onChanged: (value) {
                            setState(() => _condition[field] = value);
                            _notify();
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      );
}

/// A section that can be folded away, so optional fields do not make the
/// common intake path look long.
class _CollapsibleSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isExpanded;
  final VoidCallback onToggle;
  final Widget child;

  const _CollapsibleSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isExpanded,
    required this.onToggle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 15, 14, 15),
              child: Row(
                children: [
                  Icon(icon, size: 17, color: theme.colorScheme.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: .55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 22,
                    color:
                        theme.colorScheme.onSurface.withValues(alpha: .5),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(18),
              child: child,
            ),
          ],
        ],
      ),
    );
  }
}
