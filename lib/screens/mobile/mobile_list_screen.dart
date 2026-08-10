import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/mobile_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/database/hive_service.dart';
import '../../services/database/mobile_database_service.dart';
import '../../services/scanner/qr_scanner_service.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_dropdown.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/mobile/mobile_status_badge.dart';
import 'qr_label_dialog.dart';

/// The mobile stock screen.
///
/// A desktop data table rather than a card list: with a few hundred
/// handsets, a dense sortable grid is what makes a specific phone
/// findable.
///
/// Purchase price and profit are absent by design — this is a staff
/// screen. Only the selling price appears.
///
/// A handheld scan anywhere on this screen jumps straight to that
/// handset's details, so staff can look a phone up by scanning it rather
/// than typing an IMEI.
class MobileListScreen extends StatefulWidget {
  /// True when hosted inside the sidebar shell, which supplies its own
  /// chrome and back navigation.
  final bool embedded;

  const MobileListScreen({super.key, this.embedded = false});

  @override
  State<MobileListScreen> createState() => _MobileListScreenState();
}

class _MobileListScreenState extends State<MobileListScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  bool _appliedRouteFilter = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A status passed as a route argument pre-filters the table, so the
    // dashboard tiles can link straight to "reserved" or "in stock".
    if (_appliedRouteFilter || widget.embedded) return;
    final argument = ModalRoute.of(context)?.settings.arguments;
    if (argument is MobileStatus) {
      _appliedRouteFilter = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<MobileProvider>().setStatusFilter(argument);
        }
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openDetails(String internalId) => Navigator.pushNamed(
        context,
        AppRoutes.mobileDetails,
        arguments: internalId,
      );

  Future<void> _addMobile() async {
    await Navigator.pushNamed(context, AppRoutes.addMobile);
    if (mounted) context.read<MobileProvider>().load();
  }

  Future<void> _edit(Mobile mobile) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.editMobile,
      arguments: mobile,
    );
    if (mounted) context.read<MobileProvider>().load();
  }

  Future<void> _delete(Mobile mobile) async {
    if (mobile.isSold) {
      AppSnack.warning(
        context,
        'A sold mobile cannot be deleted — its bill depends on it.',
      );
      return;
    }

    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete ${mobile.internalId}?',
      message: 'Are you sure you want to delete this mobile? '
          'This cannot be undone.',
      detail: '${mobile.displayName}\nIMEI ${mobile.imei1}',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline,
    );
    if (!confirmed || !mounted) return;

    try {
      await context.read<MobileProvider>().deleteMobile(
            mobile.internalId,
            performedBy: context.read<AuthProvider>().userName,
          );
      if (!mounted) return;
      await context.read<DashboardProvider>().refresh();
      if (!mounted) return;
      AppSnack.success(context, '${mobile.internalId} deleted.');
    } on DatabaseException catch (e) {
      if (mounted) AppSnack.error(context, e.message);
    }
  }

  Future<void> _changeStatus(Mobile mobile, MobileStatus status) async {
    String? reservedFor;

    if (status == MobileStatus.reserved) {
      reservedFor = await _askReservationName();
      if (reservedFor == null) return;
    }

    if (!mounted) return;
    try {
      await context.read<MobileProvider>().changeStatus(
            mobile.internalId,
            status,
            reservedFor: reservedFor,
            performedBy: context.read<AuthProvider>().userName,
          );
      if (!mounted) return;
      await context.read<DashboardProvider>().refresh();
      if (!mounted) return;
      AppSnack.success(
        context,
        '${mobile.internalId} marked ${status.label}.',
      );
    } on DatabaseException catch (e) {
      if (mounted) AppSnack.error(context, e.message);
    }
  }

  Future<String?> _askReservationName() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reserve this mobile'),
        content: SizedBox(
          width: 340,
          child: AppTextField(
            controller: controller,
            label: 'Reserved for',
            hintText: 'Customer name or phone (optional)',
            autofocus: true,
            prefixIcon: const Icon(Icons.person_outline),
            onSubmitted: (v) => Navigator.of(dialogContext).pop(v.trim()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Reserve'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  void _onScan(String code) {
    final result = context.read<MobileProvider>().resolveScan(code);
    if (result.mobile == null) {
      AppSnack.error(context, 'No mobile found for "$code".');
      return;
    }
    _openDetails(result.mobile!.internalId);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MobileProvider>();

    final body = ScannerListener(
      onScan: _onScan,
      child: Column(
        children: [
          _toolbar(context, provider),
          const Divider(height: 1),
          _statusFilters(provider),
          const Divider(height: 1),
          Expanded(child: _table(context, provider)),
          _footer(context, provider),
        ],
      ),
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: body,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Mobile Stock')),
      body: body,
    );
  }

  Widget _toolbar(BuildContext context, MobileProvider provider) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Row(
        children: [
          if (widget.embedded) ...[
            const Text(
              'Mobile Stock',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 22),
          ],
          Expanded(
            child: AppSearchField(
              controller: _searchController,
              hintText: 'Search by internal ID, IMEI, brand, model, '
                  'colour… or scan a sticker',
              onChanged: provider.setSearch,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 165,
            child: AppDropdown<String>(
              value: provider.brandFilter,
              items: provider.brands,
              itemLabel: (b) => b,
              includeNull: true,
              nullLabel: 'All brands',
              hintText: 'All brands',
              prefixIcon: Icons.business_outlined,
              onChanged: provider.setBrandFilter,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 180,
            child: AppDropdown<MobileSort>(
              value: provider.sort,
              items: MobileSort.values,
              itemLabel: (s) => s.label,
              prefixIcon: Icons.swap_vert,
              onChanged: (s) {
                if (s != null) provider.setSort(s);
              },
            ),
          ),
          const SizedBox(width: 12),
          AppButton(
            text: 'Add Mobile',
            icon: Icons.add,
            onPressed: _addMobile,
          ),
        ],
      ),
    );
  }

  Widget _statusFilters(MobileProvider provider) {
    final counts = provider.countsByStatus;

    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 13),
      child: Row(
        children: [
          StatusFilterChip(
            status: null,
            count: provider.totalCount,
            isSelected: provider.statusFilter == null,
            onTap: () => provider.setStatusFilter(null),
          ),
          const SizedBox(width: 8),
          for (final status in MobileStatus.values) ...[
            StatusFilterChip(
              status: status,
              count: counts[status] ?? 0,
              isSelected: provider.statusFilter == status,
              onTap: () => provider.setStatusFilter(
                provider.statusFilter == status ? null : status,
              ),
            ),
            const SizedBox(width: 8),
          ],
          const Spacer(),
          if (provider.hasActiveFilters)
            TextButton.icon(
              onPressed: () {
                _searchController.clear();
                provider.clearFilters();
              },
              icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
              label: const Text('Clear filters'),
            ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, MobileProvider provider) {
    if (provider.isLoading && provider.allMobiles.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.lastError != null) {
      return EmptyState.error(
        message: provider.lastError!,
        onRetry: provider.load,
      );
    }

    if (provider.isEmpty) {
      return EmptyState(
        icon: Icons.smartphone_outlined,
        title: 'No mobiles in stock yet',
        message: 'Add your first handset to generate its internal ID and '
            'QR sticker.',
        actionLabel: 'Add Mobile',
        actionIcon: Icons.add,
        onAction: _addMobile,
      );
    }

    if (provider.hasNoResults) {
      return EmptyState.noResults(
        onClearFilters: () {
          _searchController.clear();
          provider.clearFilters();
        },
      );
    }

    final mobiles = provider.mobiles;

    return Scrollbar(
      controller: _scrollController,
      child: SingleChildScrollView(
        controller: _scrollController,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.of(context).size.width -
                  (widget.embedded ? 240 : 0),
            ),
            child: DataTable(
              showCheckboxColumn: false,
              columns: const [
                DataColumn(label: Text('INTERNAL ID')),
                DataColumn(label: Text('DEVICE')),
                DataColumn(label: Text('VARIANT')),
                DataColumn(label: Text('COLOUR')),
                DataColumn(label: Text('IMEI')),
                DataColumn(label: Text('PRICE'), numeric: true),
                DataColumn(label: Text('STATUS')),
                DataColumn(label: Text('ADDED')),
                DataColumn(label: Text('ACTIONS')),
              ],
              rows: [
                for (final mobile in mobiles)
                  DataRow(
                    onSelectChanged: (_) => _openDetails(mobile.internalId),
                    cells: [
                      DataCell(
                        Text(
                          mobile.internalId,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          mobile.shortName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(Formatters.orDash(mobile.variant)),
                      ),
                      DataCell(Text(Formatters.orDash(mobile.color))),
                      DataCell(
                        Text(
                          mobile.imei1.isEmpty ? '—' : mobile.imei1,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          Formatters.money(mobile.sellingPrice),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      DataCell(
                        MobileStatusBadge(
                          status: mobile.status,
                          compact: true,
                        ),
                      ),
                      DataCell(
                        Text(
                          AppDateUtils.formatShort(mobile.createdAt),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      DataCell(_rowActions(mobile)),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rowActions(Mobile mobile) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIconButton(
            icon: Icons.qr_code_2,
            tooltip: 'Print / reprint QR sticker',
            onPressed: () =>
                QrLabelDialog.show(context, mobile, isReprint: true),
          ),
          AppIconButton(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onPressed: () => _edit(mobile),
          ),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            icon: const Icon(Icons.more_horiz, size: 18),
            splashRadius: 18,
            onSelected: (action) {
              switch (action) {
                case 'details':
                  _openDetails(mobile.internalId);
                case 'reserve':
                  _changeStatus(mobile, MobileStatus.reserved);
                case 'unreserve':
                case 'in_stock':
                  _changeStatus(mobile, MobileStatus.inStock);
                case 'service':
                  _changeStatus(mobile, MobileStatus.service);
                case 'delete':
                  _delete(mobile);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'details',
                child: _MenuRow(
                  icon: Icons.open_in_new,
                  label: 'View details',
                ),
              ),
              // Status actions are offered only where they make sense —
              // a sold handset gets none of them.
              if (mobile.status == MobileStatus.inStock)
                const PopupMenuItem(
                  value: 'reserve',
                  child: _MenuRow(
                    icon: Icons.bookmark_outline,
                    label: 'Mark reserved',
                  ),
                ),
              if (mobile.status == MobileStatus.reserved)
                const PopupMenuItem(
                  value: 'unreserve',
                  child: _MenuRow(
                    icon: Icons.bookmark_remove_outlined,
                    label: 'Release reservation',
                  ),
                ),
              if (mobile.status == MobileStatus.inStock ||
                  mobile.status == MobileStatus.reserved)
                const PopupMenuItem(
                  value: 'service',
                  child: _MenuRow(
                    icon: Icons.build_outlined,
                    label: 'Send to service',
                  ),
                ),
              if (mobile.status == MobileStatus.service ||
                  mobile.status == MobileStatus.returned)
                const PopupMenuItem(
                  value: 'in_stock',
                  child: _MenuRow(
                    icon: Icons.inventory_2_outlined,
                    label: 'Return to stock',
                  ),
                ),
              if (!mobile.isSold) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'delete',
                  child: _MenuRow(
                    icon: Icons.delete_outline,
                    label: 'Delete',
                    isDestructive: true,
                  ),
                ),
              ],
            ],
          ),
        ],
      );

  Widget _footer(BuildContext context, MobileProvider provider) {
    final theme = Theme.of(context);
    final shown = provider.mobiles.length;
    final total = provider.totalCount;

    return Container(
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      child: Row(
        children: [
          Text(
            shown == total
                ? '$total mobile${total == 1 ? '' : 's'}'
                : 'Showing $shown of $total',
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: .6),
            ),
          ),
          const Spacer(),
          Icon(
            Icons.qr_code_scanner,
            size: 14,
            color: theme.colorScheme.onSurface.withValues(alpha: .4),
          ),
          const SizedBox(width: 7),
          Text(
            'Scan a sticker to open that handset',
            style: TextStyle(
              fontSize: 11.5,
              color: theme.colorScheme.onSurface.withValues(alpha: .45),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDestructive;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? Colors.red : null;
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: color),
        ),
      ],
    );
  }
}
