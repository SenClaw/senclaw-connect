import 'package:flutter/material.dart';

import '../../services/language_service.dart';
import '../../widgets/ui/hub_scaffold.dart';
import '../background/background_screen.dart';
import '../dispatch/dispatch_screen.dart';
import '../space/schedules_screen.dart';
import '../workflow/workflow_screen.dart';

/// "Tự động" tab: everything that runs without the user typing — schedules,
/// workflows, background tasks and sub-agent dispatch.
class AutomationsHub extends StatelessWidget {
  const AutomationsHub({super.key});

  @override
  Widget build(BuildContext context) => HubScaffold(
        title: tr('Tự động', 'Automations'),
        segments: [
          HubSegment(tr('Lịch trình', 'Schedules'), (_) => const SchedulesScreen()),
          HubSegment('Workflow', (_) => const WorkflowScreen()),
          HubSegment(tr('Tác vụ nền', 'Background'), (_) => const BackgroundScreen()),
          HubSegment(tr('Điều phối', 'Dispatch'), (_) => const DispatchScreen()),
        ],
      );
}
