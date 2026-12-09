import 'package:flutter/material.dart';

import '../../services/background_api.dart';
import '../../services/config_service.dart';
import '../../services/language_service.dart';
import '../../services/space_api.dart';
import '../../services/workflow_api.dart';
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
        chips: true,
        segments: [
          HubSegment(tr('Lịch trình', 'Schedules'), (_) => const SchedulesScreen(),
              createLabel: tr('+ Lịch trình', '+ Schedule'),
              count: _scheduleCount),
          HubSegment('Workflow', (_) => const WorkflowScreen(),
              count: () async => (await WorkflowApi().listDefs()).length),
          HubSegment(tr('Tác vụ nền', 'Background'), (_) => const BackgroundScreen(),
              createLabel: tr('+ Tác vụ', '+ Task'),
              count: () async =>
                  (await BackgroundApi().listTasks(limit: 1)).total),
          HubSegment(tr('Điều phối', 'Dispatch'), (_) => const DispatchScreen()),
        ],
      );
}

/// Schedules of the agent the Schedules section shows, the same scope.
Future<int?> _scheduleCount() async {
  final folder = await ConfigService().selectedAgentFolder;
  if (folder == null || folder.isEmpty) return null;
  return (await SpaceApi().listSchedules(folder)).length;
}
