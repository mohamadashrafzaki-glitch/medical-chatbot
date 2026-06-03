import 'package:dio/dio.dart';

String parseApiError(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map) {
      if (data['error'] != null) return data['error'].toString();
      if (data['message'] != null) return data['message'].toString();
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Connection timed out. Please check your internet.';
      case DioExceptionType.connectionError:
        return 'No internet connection.';
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode;
        if (status == 401) return 'Session expired. Please sign in again.';
        if (status == 403) return "You don't have permission to do this.";
        if (status == 404) return 'Not found.';
        if (status == 422) return 'Invalid request. Please check your input.';
        if (status == 429) return 'Too many requests. Please wait a moment.';
        return 'Server error. Please try again.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
  return e.toString().replaceFirst('Exception: ', '');
}
