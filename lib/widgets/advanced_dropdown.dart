import 'package:flutter/material.dart';
import 'package:traffic_incident_management/utils/design_system.dart';

class AdvancedDropdown extends StatefulWidget {
  final String labelText;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final String? hintText;

  const AdvancedDropdown({
    super.key,
    required this.labelText,
    this.value,
    required this.items,
    required this.onChanged,
    this.hintText,
  });

  @override
  State<AdvancedDropdown> createState() => _AdvancedDropdownState();
}

class _AdvancedDropdownState extends State<AdvancedDropdown> {
  bool _isOpen = false;

  void _toggleDropdown() {
    setState(() {
      _isOpen = !_isOpen;
    });
  }

  void _selectItem(String item) {
    widget.onChanged(item);
    setState(() {
      _isOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.labelText,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w500,
            fontSize: 14,
            color: BanDashiColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(BanDashiRadius.small),
            boxShadow: BanDashiShadows.smallShadow,
            border: Border.all(
              color: const Color(0xFFE8E8E8),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              GestureDetector(
                onTap: _toggleDropdown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BanDashiSpacing.md,
                    vertical: BanDashiSpacing.sm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          widget.value ?? widget.hintText ?? 'Select an option',
                          style: TextStyle(
                            fontSize: 14,
                            color: widget.value != null
                                ? BanDashiColors.textPrimary
                                : BanDashiColors.textLight,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(
                        _isOpen
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: BanDashiColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              // Options List (expandable)
              if (_isOpen) ...[
                Divider(
                  height: 1,
                  color: BanDashiColors.divider,
                ),
                SizedBox(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: widget.items.map((item) {
                        return _DropdownItem(
                          item: item,
                          isSelected: widget.value == item,
                          onTap: () => _selectItem(item),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DropdownItem extends StatefulWidget {
  final String item;
  final bool isSelected;
  final VoidCallback onTap;

  const _DropdownItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_DropdownItem> createState() => _DropdownItemState();
}

class _DropdownItemState extends State<_DropdownItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        setState(() {
          _isHovered = true;
        });
      },
      onExit: (_) {
        setState(() {
          _isHovered = false;
        });
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: double.infinity,
          color: widget.isSelected
              ? BanDashiColors.statusReportedBg
              : _isHovered
                  ? const Color(0xFFF5F5F5)
                  : Colors.transparent,
          padding: const EdgeInsets.symmetric(
            horizontal: BanDashiSpacing.md,
            vertical: BanDashiSpacing.sm,
          ),
          child: Text(
            widget.item,
            style: TextStyle(
              fontSize: 14,
              color: widget.isSelected
                  ? BanDashiColors.statusReported
                  : BanDashiColors.textPrimary,
              fontWeight:
                  widget.isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
