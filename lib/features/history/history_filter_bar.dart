import 'package:material_ui/material_ui.dart';
import '../../core/providers.dart';

class HistoryFilterBar extends StatefulWidget {
  const HistoryFilterBar({super.key, required this.onFilterChanged});

  final ValueChanged<DateFilter> onFilterChanged;

  @override
  State<HistoryFilterBar> createState() => _HistoryFilterBarState();
}

class _HistoryFilterBarState extends State<HistoryFilterBar> {
  DateTime? _selectedMonth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          const Text('Filter:'),
          const SizedBox(width: 8),
          TextButton.icon(
            icon: const Icon(Icons.calendar_month, size: 16),
            label: Text(_selectedMonth == null
                ? 'All time'
                : '${_selectedMonth!.month}/${_selectedMonth!.year}'),
            onPressed: _pickMonth,
          ),
          if (_selectedMonth != null)
            IconButton(
              icon: const Icon(Icons.clear, size: 16),
              onPressed: () {
                setState(() => _selectedMonth = null);
                widget.onFilterChanged(const DateFilter());
              },
            ),
        ],
      ),
    );
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth ?? now,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      helpText: 'Select month',
    );
    if (picked == null) return;
    final month = DateTime(picked.year, picked.month);
    final nextMonth = DateTime(picked.year, picked.month + 1);
    setState(() => _selectedMonth = month);
    widget.onFilterChanged(DateFilter(from: month, to: nextMonth));
  }
}
