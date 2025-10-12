import 'package:social_code/core/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:social_code/core/models/user.dart';
import 'package:social_code/features/explorer/bindings/explorer_binding.dart';
import 'package:social_code/features/explorer/views/explorer_screen.dart';
import 'package:social_code/features/home/bindings/home_binding.dart';
import 'package:social_code/features/home/controllers/home_controller.dart';
import 'package:social_code/features/home/views/home_screen.dart';
import 'package:social_code/features/profile/bindings/profile_binding.dart';
import 'package:social_code/features/profile/views/profile_view.dart';
import 'package:social_code/features/reels/bindings/reels_binding.dart';
import 'package:social_code/features/reels/controllers/reels_controller.dart';
import 'package:social_code/features/reels/views/reels_view.dart';

class AppController extends GetxController {
  final User myUser = Get.find<StorageService>().getUserData!;
  final RxString userImage = (Get.find<StorageService>().getUserImage ?? '').obs;

  final Rx<int> selectedIndex = 0.obs;
  int _previousIndex = 0;

  List<bool> isBindingsInitilized = List.generate(4, (index) => false);
  List<Bindings> bindings = [
    HomeBinding(),
    ExplorerBinding(),
    ReelsBinding(),
    ProfileBinding()
  ];

  Widget get selectedScreen {
    _cleanupPreviousTab(selectedIndex.value);
    _previousIndex = selectedIndex.value;
    switch (selectedIndex.value) {
      case 0:
        checkBindings(0);
        return const HomeScreen();

      case 1:
        checkBindings(1);
        return const ExplorerView();

      case 2:
        checkBindings(2);
        return const ReelsView();

      default:
        checkBindings(3);
        return ProfileView();
    }
  }

  /// Cleans up video controllers from the tab the user is leaving.
  ///
  /// This prevents idle videos from consuming memory while the user is on
  /// an entirely different screen.
  void _cleanupPreviousTab(int newIndex) {
    if (newIndex == _previousIndex) return;

    // If leaving the home tab (index 0), clean up home videos.
    if (_previousIndex == 0 && isBindingsInitilized[0]) {
      Get.find<HomeController>().cleanupAllVideos();
    }

    // If leaving the reels tab (index 2), clean up reel videos.
    if (_previousIndex == 2 && isBindingsInitilized[2]) {
      Get.find<ReelsController>().cleanupAllVideos();
    }
  }

  void checkBindings(int index) {
    if (!isBindingsInitilized[index]) {
      bindings[index].dependencies();
      isBindingsInitilized[index] = true;
    }
  }
}
