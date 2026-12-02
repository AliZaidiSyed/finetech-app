import 'package:equatable/equatable.dart';

enum NavigationTab { home, cards, history, profile, settings }

class NavigationState extends Equatable {
  final NavigationTab selectedTab;

  const NavigationState({this.selectedTab = NavigationTab.home});

  int get selectedIndex => selectedTab.index;

  bool get isHome => selectedTab == NavigationTab.home;

  @override
  List<Object?> get props => [selectedTab];
}
