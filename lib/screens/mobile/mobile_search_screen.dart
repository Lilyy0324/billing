import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/mobile_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/scanner/qr_scanner_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/id_generator.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/mobile/mobile_card.dart';

/// Quick lookup for one handset.
///
/// Distinct from the stock table, which is for browsing and managing.
/// This is the "customer is standing here holding a phone, what is it"
/// screen: scan the sticker or type an IMEI, get one answer.
///
/// A scan that resolves to exactly one handset opens it immediately —
/// making staff scan and then click would waste the whole point of the
/// scanner.
class MobileSearchScreen extends StatefulWidget {
  /// When true, tapping a result returns it to the caller instead of
  /// opening the details screen. Used to pick a handset for a bill.
  final bool isSelectionMode;

  const MobileSearchScreen({super.key, this.isSelectionMode = false});

  static Future<Mobile?> pick(BuildContext context) =>
      Navigator.of(context).push<Mobile>(
        MaterialPageRoute(
          builder: (_) => const MobileSearchScreen(isSelectionMode: true),
        ),
      );

  @override
  State<MobileSearchScreen> createState() => _MobileSearchScreenState();
}

class _MobileSearchScreenState extends State<MobileSearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  String _query = '';
  String? _scanMessage;
  bool _scanFailed = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<Mobile> get _results {
    if (_query.trim().isEmpty) return const [];
    return context
        .read<MobileProvider>()
        .allMobiles
        .where((m) => m.matches(_query))
        .toList();
  }

  void _onScan(String code) {
    final normalised = IdGenerator.normaliseScan(code);
    final result = context.read<MobileProvider>().resolveScan(normalised);

    if (result.mobile == null) {
      setState(() {
        _scanFailed = true;
        _scanMessage = 'No mobile found for "$normalised".';
        _controller.text = normalised;
        _query = normalised;
      });
      return;
    }

    setState(() {
      _scanFailed = false;
      _scanMessage = null;
    });
    _select(result.mobile!);
  }

  void _select(Mobile mobile) {
    if (widget.isSelectionMode) {
      Navigator.of(context).pop(mobile);
    } else {
      Navigator.pushNamed(
        context,
        AppRoutes.mobileDetails,
        arguments: mobile.internalId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;

    return ScannerListener(
      onScan: _onScan,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isSelectionMode ? 'Select a Mobile' : 'Find a Mobile',
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 14),
                  child: Column(
                    children: [
                      AppSearchField(
                        controller: _controller,
                        focusNode: _focusNode,
                        autofocus: true,
                        hintText: 'Scan a sticker, or type an internal ID, '
                            'IMEI, brand or model…',
                        onChanged: (value) => setState(() {
                          _query = value;
                          _scanMessage = null;
                          _scanFailed = false;
                        }),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            size: 14,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: .45),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'A handheld scan opens the matching handset '
                            'straight away.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: .5),
                            ),
                          ),
                        ],
                      ),
                      if (_scanMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: (_scanFailed
                                    ? AppColors.danger
                                    : AppColors.info)
                                .withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: (_scanFailed
                                      ? AppColors.danger
                                      : AppColors.info)
                                  .withValues(alpha: .3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _scanFailed
                                    ? Icons.error_outline
                                    : Icons.info_outline,
                                size: 16,
                                color: _scanFailed
                                    ? AppColors.danger
                                    : AppColors.info,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  _scanMessage!,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: _scanFailed
                                        ? AppColors.danger
                                        : AppColors.info,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(child: _resultsView(results)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultsView(List<Mobile> results) {
    if (_query.trim().isEmpty) {
      return const EmptyState(
        icon: Icons.qr_code_scanner,
        title: 'Scan or search',
        message: 'Scan a handset sticker with your handheld scanner, or '
            'start typing to search the stock.',
      );
    }

    if (results.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off,
        title: 'No mobile found',
        message: 'Nothing in stock matches that. Check the internal ID '
            'or IMEI and try again.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      itemCount: results.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) => MobileCard(
        mobile: results[i],
        onTap: () => _select(results[i]),
        trailing: widget.isSelectionMode
            ? Icon(
                results[i].isAvailable
                    ? Icons.add_circle_outline
                    : Icons.block,
                size: 18,
                color: results[i].isAvailable
                    ? AppColors.success
                    : AppColors.textMuted,
              )
            : null,
      ),
    );
  }
}
