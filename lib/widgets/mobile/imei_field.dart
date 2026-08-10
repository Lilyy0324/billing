import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/mobile.dart';
import '../../theme/app_colors.dart';
import '../../utils/validators.dart';
import '../common/app_text_field.dart';

/// An IMEI entry field.
///
/// Does three things a plain text field does not:
///
///  * Restricts input to digits, so a stray letter never reaches
///    validation in the first place.
///  * Checks for a duplicate IMEI **as the user finishes the field**,
///    via [findOwner], rather than only on submit — discovering the phone
///    is already in stock after filling in fifteen other fields is a
///    genuinely annoying way to find out.
///  * Reports a failed Luhn check as a *warning*, not an error. Grey
///    market and refurbished handsets do circulate with IMEIs that fail
///    the check digit, and refusing to stock a phone the shop physically
///    has would be worse than flagging it.
class ImeiField extends StatefulWidget {
  final TextEditingController controller;
  final String label;

  /// IMEI 1 is mandatory, IMEI 2 optional.
  final bool isRequired;

  /// Looks up the handset already holding this IMEI, or `null`.
  final Mobile? Function(String imei)? findOwner;

  /// Called when a duplicate is found, so the parent can offer to open
  /// the existing record.
  final void Function(Mobile owner)? onDuplicateTapped;

  final void Function(String)? onChanged;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final String? helperText;

  const ImeiField({
    super.key,
    required this.controller,
    this.label = 'IMEI 1',
    this.isRequired = true,
    this.findOwner,
    this.onDuplicateTapped,
    this.onChanged,
    this.focusNode,
    this.textInputAction,
    this.helperText,
  });

  @override
  State<ImeiField> createState() => _ImeiFieldState();
}

class _ImeiFieldState extends State<ImeiField> {
  Mobile? _duplicateOwner;
  bool _failsLuhn = false;
  late final FocusNode _focusNode;
  late final bool _ownsFocusNode;

  @override
  void initState() {
    super.initState();
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    if (_ownsFocusNode) _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) _check();
  }

  /// Runs the duplicate and Luhn checks. Only meaningful once the IMEI is
  /// a plausible length, so it does not shout at a half-typed number.
  void _check() {
    final value = widget.controller.text.trim();

    if (value.isEmpty || Validators.imei2(value) != null) {
      if (_duplicateOwner != null || _failsLuhn) {
        setState(() {
          _duplicateOwner = null;
          _failsLuhn = false;
        });
      }
      return;
    }

    final owner = widget.findOwner?.call(value);
    final luhnFails = value.length == 15 && !Validators.passesLuhn(value);

    if (owner != _duplicateOwner || luhnFails != _failsLuhn) {
      setState(() {
        _duplicateOwner = owner;
        _failsLuhn = luhnFails;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppTextField(
          controller: widget.controller,
          focusNode: _focusNode,
          label: widget.label,
          isRequired: widget.isRequired,
          hintText: widget.isRequired
              ? 'Enter 15-digit IMEI'
              : 'Optional — dual-SIM only',
          helperText: widget.helperText,
          keyboardType: TextInputType.number,
          textInputAction: widget.textInputAction,
          maxLength: 17,
          prefixIcon: const Icon(Icons.tag),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: widget.isRequired ? Validators.imei1 : Validators.imei2,
          onChanged: (value) {
            widget.onChanged?.call(value);
            // Clear a stale duplicate warning as soon as the value
            // changes; it is re-checked on blur.
            if (_duplicateOwner != null || _failsLuhn) {
              setState(() {
                _duplicateOwner = null;
                _failsLuhn = false;
              });
            }
            // A scanner fills the whole field at once, so check
            // immediately at full length rather than waiting for blur.
            if (value.trim().length >= 15) _check();
          },
        ),
        if (_duplicateOwner != null) ...[
          const SizedBox(height: 6),
          _Notice(
            color: AppColors.danger,
            icon: Icons.error_outline,
            text: 'IMEI already exists in stock as '
                '${_duplicateOwner!.internalId} '
                '(${_duplicateOwner!.shortName}).',
            actionLabel: widget.onDuplicateTapped == null ? null : 'View',
            onAction: widget.onDuplicateTapped == null
                ? null
                : () => widget.onDuplicateTapped!(_duplicateOwner!),
          ),
        ] else if (_failsLuhn) ...[
          const SizedBox(height: 6),
          const _Notice(
            color: AppColors.warning,
            icon: Icons.info_outline,
            text: 'This IMEI does not pass the standard check digit. '
                'Double-check it — you can still save it if it is correct.',
          ),
        ],
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Notice({
    required this.color,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: .3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11.5, height: 1.4, color: color),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
