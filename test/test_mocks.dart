import 'package:dio/dio.dart';
import 'package:social_code/core/network/api_service.dart';
import 'package:social_code/core/services/storage_service.dart';
import 'package:social_code/features/auth/services/auth_service.dart';
import 'package:mockito/annotations.dart';

@GenerateNiceMocks([
  MockSpec<ApiService>(),
  MockSpec<StorageService>(),
  MockSpec<AuthService>(),
  MockSpec<Dio>(),
])
void main() {}
