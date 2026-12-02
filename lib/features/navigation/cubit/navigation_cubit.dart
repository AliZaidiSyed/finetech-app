import 'package:flutter_bloc/flutter_bloc.dart';

import 'navigation_state.dart';

class NavigationCubit extends Cubit<NavigationState> {
  NavigationCubit() : super(const NavigationState());

  void selectTab(NavigationTab tab) {
    if (isClosed || state.selectedTab == tab) {
      return;
    }

    emit(NavigationState(selectedTab: tab));
  }

  void changeIndex(int index) {
    if (index < 0 || index >= NavigationTab.values.length) {
      return;
    }

    selectTab(NavigationTab.values[index]);
  }

  void goHome() {
    selectTab(NavigationTab.home);
  }
}
