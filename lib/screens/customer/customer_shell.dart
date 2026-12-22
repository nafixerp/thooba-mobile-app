import 'package:flutter/material.dart';

import 'home_tab.dart';
import 'my_schemes_tab.dart';
import 'payments_tab.dart';
import 'products_screen.dart';
import 'profile_tab.dart';
import '../../widgets/motion.dart';

/// Bottom-tab container for a signed-in customer.
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _index = 0;
  int _schemesTick = 0;
  int _paymentsTick = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedTabStage(
        index: _index,
        children: [
          const HomeTab(),
          // The catalogue, shown inside the shell so it keeps the tab bar.
          Scaffold(
            appBar: AppBar(title: const Text('Jewellery')),
            body: const ProductsScreen(showAppBar: false),
          ),
          MySchemesTab(refreshTick: _schemesTick),
          PaymentsTab(refreshTick: _paymentsTick),
          const ProfileTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        animationDuration: AppMotion.medium,
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          if (i == 2) _schemesTick++;
          if (i == 3) _paymentsTick++;
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.diamond_outlined),
            selectedIcon: Icon(Icons.diamond),
            label: 'Jewellery',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: 'Schemes',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Payments',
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
