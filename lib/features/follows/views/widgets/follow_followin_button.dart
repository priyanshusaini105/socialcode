import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:social_code/core/models/user.dart';
import 'package:social_code/core/theme/my_dark_styles.dart';
import 'package:social_code/core/theme/my_styles.dart';

class FollowButton extends StatelessWidget {
  FollowButton({
    super.key,
    required this.user,
    required this.unFollow,
    required this.follow,
  }) {
    doIFollowHim = RxBool(user.doIFollowHim);
  }

  final User user;
  late final RxBool doIFollowHim;
  final Function(String userId) unFollow;
  final Function(String userId) follow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30.sp,
      width: 100.sp,
      child: Obx(
        () => doIFollowHim.isTrue
            ? ElevatedButton(
                onPressed: () async {
                  final isSuccess = await unFollow(user.id);
                  if (isSuccess) {
                    doIFollowHim(false);
                  }
                },
                child: const Text('Following'),
              )
            : ElevatedButton(
                style: Theme.of(context).brightness == Brightness.dark
                    ? MyDarkStyles.getAuthButtonStyle()
                    : MyStyles.getAuthButtonStyle(),
                onPressed: () async {
                  final isSuccess = await follow(user.id);
                  if (isSuccess) {
                    doIFollowHim(true);
                  }
                },
                child: const Text('Follow'),
              ),
      ),
    );
  }
}
