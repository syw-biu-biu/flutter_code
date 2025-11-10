// lib/shared/models/api_response.dart
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final int? code; // 后端自定义的状态码

  ApiResponse({required this.success, this.data, this.message, this.code});

  // 方便从 Map 转换，实际项目中后端返回的结构可能不同，需要相应调整
  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic json)? fromJsonT,
  ) {
    return ApiResponse<T>(
      success:
          json['success'] ??
          (json['code'] == 0 || json['code'] == 200), // 根据后端实际情况判断成功
      code: json['code'] as int?,
      message: json['message'] as String?,
      data:
          json['data'] != null && fromJsonT != null
              ? fromJsonT(json['data'])
              : json['data'] as T?,
    );
  }
}
