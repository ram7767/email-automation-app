import 'package:email_automation/core/responsive/breakpoints.dart';
import 'package:flutter/material.dart';

class AdaptiveDestination {
  const AdaptiveDestination({required this.icon, required this.label});
  final IconData icon;
  final String label;
}

class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    required this.destinations,
    required this.currentIndex,
    required this.onSelect,
    required this.body,
    this.appBarTitle,
    this.floatingActionButton,
    super.key,
  });

  final List<AdaptiveDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final Widget body;
  final String? appBarTitle;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final size = Breakpoints.of(context);
    final useRail = size != WindowSize.compact;
    final extended = size == WindowSize.expanded ||
        size == WindowSize.large ||
        size == WindowSize.extraLarge;

    if (!useRail) {
      return Scaffold(
        appBar: appBarTitle != null ? AppBar(title: Text(appBarTitle!)) : null,
        body: SafeArea(child: body),
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: onSelect,
          destinations: [
            for (final d in destinations)
              NavigationDestination(icon: Icon(d.icon), label: d.label),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: appBarTitle != null ? AppBar(title: Text(appBarTitle!)) : null,
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              extended: extended,
              selectedIndex: currentIndex,
              onDestinationSelected: onSelect,
              labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(icon: Icon(d.icon), label: Text(d.label)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}
