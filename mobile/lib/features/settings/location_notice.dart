// OWNER: Member 4. The neutral notice about the location / time zone (list and /settings/location).
import 'package:flutter/material.dart';

import '../../shared/models/models.dart';
import 'settings_groups.dart';

class LocationNotice extends StatelessWidget {
  const LocationNotice({super.key, required this.settings});
  final UserSettings? settings;

  @override
  Widget build(BuildContext context) {
    final lines = locationNotices(settings, now: DateTime.now());
    if (lines.isEmpty) return const SizedBox.shrink();
    return Card(
      child: ListTile(leading: const Icon(Icons.info_outline), title: Text(lines.join('\n'), style: Theme.of(context).textTheme.bodyMedium)),
    );
  }
}
