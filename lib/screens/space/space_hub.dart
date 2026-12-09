import 'package:flutter/material.dart';

import '../../services/language_service.dart';
import '../../widgets/ui/hub_scaffold.dart';
import '../wiki/wiki_screen.dart';
import 'space_screen.dart';

/// "Space" tab: the user's own things — Space Apps, notes, calendar, wiki.
class SpaceHub extends StatelessWidget {
  const SpaceHub({super.key});

  @override
  Widget build(BuildContext context) => HubScaffold(
        title: 'Space',
        segments: [
          HubSegment(tr('Ứng dụng', 'Apps'), (_) => const AppsScreen()),
          HubSegment(tr('Ghi chú', 'Notes'), (_) => const NotesScreen()),
          HubSegment(tr('Lịch', 'Calendar'), (_) => const CalendarScreen()),
          HubSegment('Wiki', (_) => const WikiScreen()),
        ],
      );
}
