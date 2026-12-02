import 'package:dio/dio.dart';

class DioClient {
  DioClient._();

  static Dio withTimeouts({
    required Duration connectTimeout,
    Duration? sendTimeout,
    Duration? receiveTimeout,
  }) => Dio(
    BaseOptions(
      connectTimeout: connectTimeout,
      sendTimeout: sendTimeout,
      receiveTimeout: receiveTimeout,
    ),
  );
}
