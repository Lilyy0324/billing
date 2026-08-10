import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/mobile_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/database/hive_service.dart';
import '../../services/database/mobile_database_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/mobile/mobile_form.dart';
import '../../widgets/mobile/mobile_status_badge.dart';

/// Edits an existing handset.
///
/// Shares [MobileForm] with the Add screen, so the two can never drift
/// apart in validation or field layout. The differences are: the internal
/// ID is the real, already-allocated one rather than a preview, and a
/// sold handset is read-only.
///
/// A sold handset is locked because its bill snapshot records what was
/// actually sold; editing the record afterwards would make the stock and
/// the customer's receipt disagree.
class EditMobileScreen extends StatefulWidget {
  final Mobile mobile;

  const EditMobileScreen({super.key, required this.mobile});

  @override
  State<EditMobileScreen> createState() => _EditMobileScreenState();
}

class _EditMobileScreenState extends State<EditMobileScreen> {
  final _formGlobalKey = GlobalKey<MobileFormState>();

  bool _isSaving = false;
  String? _saveError;

  bool get _isLocked => widget.mobile.isSold;

  Future<bool> _confirmDiscard() async {
    if (_isLocked) return true;
    return ConfirmationDialog.show(
      context,
      title: 'Discard changes?',
      message: 'Any changes you have made will be lost.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
      isDestructive: true,
      icon: Icons.undo,
    );
  }

  Future<void> _cancel() async {
    final shouldDiscard = await _confirmDiscard();
    if (!shouldDiscard || !mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _save() async {
    final form = _formGlobalKey.currentState;
    if (form == null || !form.validate()) {
      setState(() => _saveError =
          'Please correct the highlighted fields before saving.');
      return;
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      final saved = await context.read<MobileProvider>().updateMobile(
            form.buildMobile(),
            performedBy: context.read<AuthProvider>().userName,
          );

      if (!mounted) return;
      await context.read<DashboardProvider>().refresh();
      if (!mounted) return;

      AppSnack.success(context, '${saved.internalId} updated.');
      Navigator.of(context).pop(saved);
    } on DuplicateEntryException catch (e) {
      setState(() => _saveError = e.message);
    } on DatabaseException catch (e) {
      setState(() => _saveError = e.message);
    } catch (_) {
      setState(() =>
          _saveError = 'Unable to save mobile. Please try again.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MobileProvider>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Edit ${widget.mobile.internalId}'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancel,
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              children: [
                _identityBanner(),
                if (_isLocked) ...[
                  const SizedBox(height: 16),
                  _lockedBanner(),
                ],
                const SizedBox(height: 16),
                // `AbsorbPointer` rather than a disabled variant of every
                // field: it makes the whole form non-interactive in one
                // place, and cannot be forgotten for one control.
                AbsorbPointer(
                  absorbing: _isLocked,
                  child: Opacity(
                    opacity: _isLocked ? 0.62 : 1,
                    child: MobileForm(
                      key: _formGlobalKey,
                      initial: widget.mobile,
                      brandSuggestions: provider.brands,
                      findImeiOwner: (imei) => provider.imeiOwner(
                        imei,
                        excludingInternalId: widget.mobile.internalId,
                      ),
                      onDuplicateTapped: (owner) => Navigator.pushNamed(
                        context,
                        AppRoutes.mobileDetails,
                        arguments: owner.internalId,
                      ),
                    ),
                  ),
                ),
                if (_saveError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: .3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 17,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            _saveError!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                Row(
                  children: [
                    AppButton.secondary(
                      text: 'Cancel',
                      onPressed: _isSaving ? null : _cancel,
                    ),
                    const Spacer(),
                    AppButton(
                      text: 'Save Changes',
                      icon: Icons.save_outlined,
                      size: AppButtonSize.large,
                      isLoading: _isSaving,
                      onPressed: _isLocked || _isSaving ? null : _save,
                      tooltip: _isLocked
                          ? 'Sold handsets cannot be edited'
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _identityBanner() => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: AppGeneratedField(
                  label: 'Internal ID',
                  value: widget.mobile.internalId,
                  helperText: 'Permanent. It matches the QR sticker '
                      'already on this handset.',
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Current status',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    MobileStatusBadge(status: widget.mobile.status),
                    const SizedBox(height: 12),
                    Text(
                      'Status is changed from the stock list or the '
                      'details screen, not from this form.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: .55),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _lockedBanner() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.statusSold.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.statusSold.withValues(alpha: .3),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.lock_outline,
              size: 17,
              color: AppColors.statusSold,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                'This handset has been sold'
                '${widget.mobile.billNumber == null
                    ? ''
                    : ' on ${widget.mobile.billNumber}'}, '
                    'so its details are locked. The bill records exactly '
                    'what the customer bought, and editing this record '
                    'would make the two disagree.',
                style: const TextStyle(fontSize: 12.5, height: 1.45),
              ),
            ),
          ],
        ),
      );
}
