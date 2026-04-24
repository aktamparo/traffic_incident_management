
import 'package:flutter/material.dart';
import 'package:traffic_incident_management/utils/design_system.dart';

class CustomDropdownField extends StatelessWidget {
  final String labelText;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final String? hintText;

  const CustomDropdownField({
    super.key,
    required this.labelText,
    this.value,
    required this.items,
    required this.onChanged,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          labelText,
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
          ),
          child: DropdownButtonFormField<String>(
            value: value,
            hint: hintText != null ? Text(hintText!) : null,
            isExpanded: true,
            onChanged: onChanged,
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(
                  horizontal: BanDashiSpacing.md, vertical: BanDashiSpacing.sm),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
            dropdownColor: BanDashiColors.white,
            borderRadius: BorderRadius.circular(BanDashiRadius.small),
            items: items.map<DropdownMenuItem<String>>((String item) {
              return DropdownMenuItem<String>(
                value: item,
                child: Container(
                  color: value == item ? BanDashiColors.statusReportedBg : null,
                  child: Text(item),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
