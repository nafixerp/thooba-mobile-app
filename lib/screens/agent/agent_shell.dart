import 'package:flutter/material.dart';

import 'agent_customers_tab.dart';
import 'agent_dashboard_tab.dart';
import 'agent_due_tab.dart';
import 'agent_profile_tab.dart';
import '../../widgets/motion.dart';

/// Bottom-tab container for a signed-in agent.
class AgentShell extends StatefulWidget {
  const AgentShell({super.key});

  @override
  State<AgentShell> createState() => _AgentShellState();
}

class _AgentShellState extends State<AgentShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedTabStage(
        index: _index,
        children: const [
          AgentDashboardTab(),
          AgentCustomersTab(),
          AgentDueTab(),
          AgentProfileTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        animationDuration: AppMotion.medium,
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Customers',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available),
            label: 'Due List',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
