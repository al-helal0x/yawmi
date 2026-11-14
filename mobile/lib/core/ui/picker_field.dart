// OWNER: Member 4. Version-proof "dropdown": a tappable field that opens a bottom sheet with the options.
import 'package:flutter/material.dart';

class PickerField<T> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labelOf,
    this.icon,
  });

  final String label;
  final T? value;
  final List<T> options;
  final ValueChanged<T> onChanged;
  final String Function(T)? labelOf;
  final IconData? icon;

  String _text(T v) => labelOf != null ? labelOf!(v) : v.toString();

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<_Box<T>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final o in options)
                ListTile(
                  title: Text(_text(o)),
                  trailing: o == value ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(ctx).pop(_Box<T>(o)),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) onChanged(picked.value); // boxed so a nullable option ("none") can be told apart from dismissing
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _open(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          prefixIcon: icon == null ? null : Icon(icon),
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(value == null ? '—' : _text(value as T)),
      ),
    );
  }
}

class _Box<T> {
  const _Box(this.value);
  final T value;
}
