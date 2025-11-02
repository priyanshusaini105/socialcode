import 'package:social_code/core/network/api_service.dart';
import 'package:dio/dio.dart';

import 'package:social_code/core/models/user.dart';
import 'package:social_code/main.dart';

import 'package:social_code/core/utils/constants/api.dart';
import 'package:social_code/core/utils/custom_snackbar.dart';
import 'package:social_code/core/utils/helpers.dart';

Future<User> fetchSearchHistoryService(String userId) async {
  try {
    final response = await ApiService.to.get(Api.SEARCH_HISTORY_URL);
    final data = response.data['data'];
    logger.i(response.data);

    return User.fromMap(data);
  } on DioException catch (e) {
    logger.e(e.response);

    CustomSnackBar.showCustomErrorSnackBar(
      message: formatErrorMsg(e.message),
    );
    rethrow;
  }
}
