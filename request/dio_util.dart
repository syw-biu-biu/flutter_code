import 'dart:io';
import 'package:b2b2c_shop_flutter/utils/user/user_singleton.dart';
import 'package:dio/dio.dart';
import 'package:b2b2c_shop_flutter/config/environment/environment.dart';
import 'package:b2b2c_shop_flutter/utils/request/api_response.dart';
import 'package:b2b2c_shop_flutter/utils/image_compress_util.dart';
import 'package:b2b2c_shop_flutter/utils/device_info_util.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

class _MyDio {
  factory _MyDio() => _instance ??= _MyDio._();

  static _MyDio? _instance;
  final _options = BaseOptions(
    baseUrl: Environment().config.apiBaseUrl,
    connectTimeout: const Duration(seconds: 30), // 连接超时
    receiveTimeout: const Duration(seconds: 30), // 响应超时
    sendTimeout: const Duration(seconds: 30), // 请求超时
  );
  Dio? dio;

  _MyDio._() {
    dio = Dio(_options);
    // try {
    dio!.interceptors.add(QueuedInterceptorsWrapper(onRequest: _onRequest, onResponse: _onResponse, onError: _onError));
    if (kDebugMode) {
      dio!.interceptors.add(LogInterceptor(requestBody: true, responseBody: true, requestHeader: true, responseHeader: false, error: true));
    }
    // } catch (e) {
    //   print('Dio 初始化失败: $e');
    // }

    _instance = this;
  }
  // 请求拦截
  static Future<void> _onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    // 统一添加认证 token
    String? token = UserSingleton().token;
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
      if (kDebugMode) {
        print('token = $token');
      }
    }

    // ✅ 添加动态User-Agent（关键：解决PC和手机互相顶号问题）
    try {
      final deviceInfo = DeviceInfoUtil();
      final userAgent = await deviceInfo.getUserAgent();
      options.headers['User-Agent'] = userAgent;
      if (kDebugMode) {
        print('User-Agent = $userAgent');
      }
    } catch (e) {
      // 如果获取失败，使用默认移动端User-Agent
      options.headers['User-Agent'] = 'Mozilla/5.0 (Mobile; B2B2CShop/1.0.0)';
      if (kDebugMode) {
        print('获取User-Agent失败，使用默认值: $e');
      }
    }

    return handler.next(options);
  }

  static void _onResponse(Response response, ResponseInterceptorHandler handler) {
    // 检查响应状态码
    if (response.statusCode == 200) {
      // 检查业务状态码（假设后端返回的数据结构中有 code 字段）
      if (response.data is Map && response.data.containsKey('code')) {
        int code = response.data['code'];
        if (code != 0 && code != 200) {
          // 假设 0 或 200 表示成功
          // 业务层面的错误，可以在这里统一处理
          // String message = response.data['message'] ?? '请求失败';
          // EasyLoading.showError(message);
          // 可以选择修改响应或者继续传
          if (code == 401) {
            // 未授权或登录已过期，清除登录信息并跳转到登录页
            _handleUnauthorized();
            return;
          }
        }
      }
    }

    // 继续传递响应
    return handler.next(response);
  }

  // 处理未授权情况（401错误）
  static Future<void> _handleUnauthorized() async {
    // 显示提示信息
    EasyLoading.showInfo('登录已过期，请重新登录');

    // 使用全局导航键跳转到登录页面
    // 注意：需要在应用中定义全局导航键，这里假设已经定义
    // 如果没有全局导航键，可以使用其他方式，如事件总线通知主页面进行跳转
    Future.delayed(const Duration(seconds: 2), () {
      _instance = null;
      UserSingleton.resetInit();
    });
  }

  // 错误拦截
  static void _onError(DioException e, ErrorInterceptorHandler handler) {
    EasyLoading.dismiss(); // 如果有请求错误，确保关闭loading
    var responseData = e.response?.data;
    String errorMsg = "请求失败，请稍后重试";
    int? statusCode = responseData?['code'] ?? e.response?.statusCode;

    // 处理 401 未授权错误
    if (statusCode == 401) {
      _handleUnauthorized();
      return handler.next(e);
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        errorMsg = "网络连接超时";
        break;
      case DioExceptionType.badResponse:
        // 根据状态码处理
        if (statusCode == 403) {
          errorMsg = "无权限访问";
        } else if (statusCode == 404) {
          errorMsg = "请求的资源未找到";
        } else if (statusCode == 500) {
          errorMsg = "服务器内部错误";
        } else {
          // 尝试从响应体中获取错误信息
          final responseData = e.response?.data;
          if (responseData is Map && responseData.containsKey('message')) {
            errorMsg = responseData['message'] ?? errorMsg;
          }
        }
        break;
      case DioExceptionType.cancel:
        errorMsg = "请求已取消";
        break;
      case DioExceptionType.connectionError:
        errorMsg = "网络连接错误，请检查网络设置";
        break;
      case DioExceptionType.unknown:
      default:
        errorMsg = "发生未知错误: ${e.message}";
        break;
    }
    // 可以通过 EasyLoading 显示错误提示，或者抛出自定义异常由业务层处理
    EasyLoading.showError(errorMsg, duration: const Duration(seconds: 3));
    // 为了让业务层也能感知到错误，我们继续将 DioException 传递下去
    // 或者你可以封装成自定义的 AppException
    return handler.next(e);
  }
}

class DioUtil {
  // --- 通用请求方法 ---

  Future<ApiResponse<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    bool showLoading = false,
    String? loadingText = '加载中...',
    T Function(dynamic json)? fromJsonT, // 用于复杂对象的转换
  }) async {
    if (showLoading) EasyLoading.show(status: loadingText);
    try {
      options ??= Options(
        headers: {
          'Content-Type': 'application/json', // 设置请求头
          'Accept': 'application/json',
        },
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
        receiveTimeout: const Duration(seconds: 30), // 响应超时
        sendTimeout: const Duration(seconds: 30), // 请求超时
      );
      // 使用传入的 options 或使用 DioUtil.options 作为默认选项
      queryParameters ??= {};
      Map<String, dynamic> dataMap = Map<String, dynamic>.from(queryParameters);
      dataMap['applicationType'] = 'app';
      queryParameters = dataMap;

      Response response = await _MyDio().dio!.get(path, queryParameters: queryParameters, options: options);
      if (showLoading) EasyLoading.dismiss();
      // 假设后端直接返回符合 ApiResponse 结构的数据，或者业务层需要的原始数据
      // 如果后端返回的数据结构是 { "code": 0, "message": "success", "data": ... }
      // 那么这里需要将 response.data 转换为 ApiResponse
      // 为简化，这里假设 response.data 就是业务数据 T，或者需要转换的 Map

      if (response.data is Map<String, dynamic>) {
        return ApiResponse.fromJson(response.data as Map<String, dynamic>, fromJsonT);
      } else {
        // 如果返回的不是 Map，可能需要不同的处理方式
        // 或者直接认为 data 部分就是 T 类型
        return ApiResponse<T>(success: true, data: response.data as T);
      }
    } on DioException catch (e) {
      if (showLoading) EasyLoading.dismiss(); // 确保错误时也关闭loading
      // _onError 已经处理了 EasyLoading.showError
      // 这里返回一个表示失败的 ApiResponse

      return ApiResponse<T>(success: false, data: e.response?.data as T, message: e.response?.data?['message'] ?? e.message ?? "请求失败", code: e.response?.data?['code'] ?? e.response?.statusCode);
    } catch (e) {
      if (showLoading) EasyLoading.dismiss();
      EasyLoading.showError('发生意外错误: $e');
      return ApiResponse<T>(success: false, message: '发生意外错误: $e');
    }
  }

  Future<ApiResponse<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    bool showLoading = false,
    String? loadingText = '加载中...',
    T Function(dynamic json)? fromJsonT,
  }) async {
    if (showLoading) EasyLoading.show(status: loadingText);
    try {
      // 使用传入的 options 或使用 DioUtil.options 作为默认选项

      options ??= Options(
        headers: {
          'Content-Type': 'application/json', // 设置请求头
          'Accept': 'application/json',
        },
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
        receiveTimeout: const Duration(seconds: 30), // 响应超时
        sendTimeout: const Duration(seconds: 30), // 请求超时
      );

      if (data != null && data is Map) {
        Map<String, dynamic> dataMap = Map<String, dynamic>.from(data);
        dataMap['applicationType'] = 'app';
        data = dataMap;
      }
      if (queryParameters != null) {
        Map<String, dynamic> dataMap = Map<String, dynamic>.from(queryParameters);
        dataMap['applicationType'] = 'app';
        queryParameters = dataMap;
      }
      Response response = await _MyDio().dio!.post(path, data: data, queryParameters: queryParameters, options: options);
      if (showLoading) EasyLoading.dismiss();
      if (response.data is Map<String, dynamic>) {
        return ApiResponse.fromJson(response.data as Map<String, dynamic>, fromJsonT);
      } else {
        return ApiResponse<T>(success: true, data: response.data as T);
      }
    } on DioException catch (e) {
      if (showLoading) EasyLoading.dismiss();
      return ApiResponse<T>(success: false, message: e.response?.data?['message'] ?? e.message ?? "请求失败", code: e.response?.statusCode);
    } catch (e) {
      if (showLoading) EasyLoading.dismiss();
      EasyLoading.showError('发生意外错误: $e');
      return ApiResponse<T>(success: false, message: '发生意外错误: $e');
    }
  }

  // 文件上传方法
  Future<ApiResponse<T>> uploadFile<T>({
    String? path = '/common/upload',
    required String filePath,
    String? fileName,
    String fileKey = 'file',
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    bool showLoading = false,
    String? loadingText = '上传中...',
    T Function(dynamic json)? fromJsonT,
    ProgressCallback? onSendProgress,
    double? maxFileSizeInMB = 1.0, // 默认限制文件大小为1MB
    bool isCompress = false, // 默认不压缩
  }) async {
    if (showLoading) EasyLoading.show(status: loadingText);
    String? tempCompressedPath; // 用于跟踪临时压缩文件，上传后删除
    try {
      String finalFilePath = filePath;

      // 检查文件大小并压缩（如果是图片）
      if (isCompress) {
        final file = File(filePath);
        if (await file.exists()) {
          final fileSize = await file.length();
          final fileSizeInMB = fileSize / (1024 * 1024); // 转换为MB

          // 如果文件大小超过限制，尝试压缩图片
          if (fileSizeInMB > (maxFileSizeInMB ?? 1.0)) {
            // 检查是否为图片文件
            final extension = filePath.toLowerCase().split('.').last;
            final isImageFile = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(extension);

            if (isImageFile) {
              // 压缩图片（保持质量不变，只调整尺寸）
              final compressedPath = await ImageCompressUtil.compressImageIfNeeded(
                filePath: filePath,
                maxFileSizeInMB: maxFileSizeInMB ?? 1.0,
                minSize: 400,
              );
              
              // 如果压缩成功且返回了新路径，使用压缩后的文件
              if (compressedPath != filePath) {
                finalFilePath = compressedPath;
                tempCompressedPath = compressedPath; // 标记为临时文件，上传后删除
              }
            }
          }
        }
      }

      // 创建 FormData
      FormData formData = FormData();

      // 添加文件
      formData.files.add(MapEntry(fileKey, await MultipartFile.fromFile(finalFilePath, filename: fileName ?? finalFilePath.split('/').last)));

      // 添加其他数据
      if (data != null) {
        data.forEach((key, value) {
          formData.fields.add(MapEntry(key, value.toString()));
        });
      }

      options ??= Options(
        headers: {'Content-Type': 'multipart/form-data', 'Accept': 'application/json'},
        receiveTimeout: const Duration(seconds: 60), // 文件上传可能需要更长时间
        sendTimeout: const Duration(seconds: 60),
      );

      Response response = await _MyDio().dio!.post('$path', data: formData, queryParameters: queryParameters, options: options, onSendProgress: onSendProgress);

      // 上传成功后，删除临时压缩文件
      if (tempCompressedPath != null) {
        try {
          final tempFile = File(tempCompressedPath);
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (e) {
          debugPrint('删除临时压缩文件失败: $e');
        }
      }

      if (showLoading) EasyLoading.dismiss();

      if (response.data is Map<String, dynamic>) {
        return ApiResponse.fromJson(response.data as Map<String, dynamic>, fromJsonT);
      } else {
        return ApiResponse<T>(success: true, data: response.data as T);
      }
    } on DioException catch (e) {
      // 发生错误时也要清理临时文件
      if (tempCompressedPath != null) {
        try {
          final tempFile = File(tempCompressedPath);
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (deleteError) {
          debugPrint('删除临时压缩文件失败: $deleteError');
        }
      }
      if (showLoading) EasyLoading.dismiss();
      return ApiResponse<T>(success: false, message: e.response?.data?['message'] ?? e.message ?? "文件上传失败", code: e.response?.statusCode);
    } catch (e) {
      // 发生错误时也要清理临时文件
      if (tempCompressedPath != null) {
        try {
          final tempFile = File(tempCompressedPath);
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (deleteError) {
          debugPrint('删除临时压缩文件失败: $deleteError');
        }
      }
      if (showLoading) EasyLoading.dismiss();
      EasyLoading.showError('文件上传发生意外错误: $e');
      return ApiResponse<T>(success: false, message: '文件上传发生意外错误: $e');
    }
  }

  // 批量文件上传方法 - 通过遍历调用单文件上传实现
  Future<ApiResponse<List<String>>> uploadMultipleFiles<T>({
    String? path = '/common/upload',
    required List<String> filePaths,
    List<String>? fileNames,
    String fileKey = 'file',
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    bool showLoading = false,
    String? loadingText = '批量上传中...',
    String Function(dynamic json)? fromJsonT,
    ProgressCallback? onSendProgress,
  }) async {
    if (showLoading) EasyLoading.show(status: loadingText);

    try {
      List<String> results = [];
      List<String> errorMessages = [];

      // 遍历每个文件，调用单文件上传方法
      for (int i = 0; i < filePaths.length; i++) {
        String filePath = filePaths[i];
        String? fileName = (fileNames != null && i < fileNames.length) ? fileNames[i] : null;

        try {
          // 调用单文件上传方法，不显示加载状态（由外层控制）
          ApiResponse<Map<String, dynamic>> response = await uploadFile<Map<String, dynamic>>(
            path: path,
            filePath: filePath,
            fileName: fileName,
            fileKey: fileKey,
            data: data,
            queryParameters: queryParameters,
            options: options,
            showLoading: false, // 不显示单个文件的加载状态
            // fromJsonT: fromJsonT,
            onSendProgress: onSendProgress,
          );

          if (response.success && response.data != null) {
            results.add(response.data?['imgUrl']);
          } else {
            errorMessages.add('文件 ${fileName ?? filePath.split('/').last} 上传失败: ${response.message}');
          }
        } catch (e) {
          errorMessages.add('文件 ${fileName ?? filePath.split('/').last} 上传异常: $e');
        }
      }

      if (showLoading) EasyLoading.dismiss();

      // 如果有错误，返回失败结果
      if (errorMessages.isNotEmpty) {
        return ApiResponse<List<String>>(success: false, message: errorMessages.join('; '), data: results.isNotEmpty ? results : null);
      }

      // 全部成功，返回成功结果
      return ApiResponse<List<String>>(success: true, message: '批量上传成功', data: results);
    } catch (e) {
      if (showLoading) EasyLoading.dismiss();
      EasyLoading.showError('批量上传发生意外错误: $e');
      return ApiResponse<List<String>>(success: false, message: '批量上传发生意外错误: $e');
    }
  }

  // 视频上传方法
  Future<ApiResponse<T>> uploadVideo<T>({
    String? path = '/common/uploadVideo',
    required String videoPath,
    String? fileName,
    String fileKey = 'file',
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    bool showLoading = false,
    String? loadingText = '视频上传中...',
    T Function(dynamic json)? fromJsonT,
    ProgressCallback? onSendProgress,
  }) async {
    if (showLoading) EasyLoading.show(status: loadingText);
    try {
      // 创建 FormData
      FormData formData = FormData();

      // 添加视频文件
      formData.files.add(MapEntry(fileKey, await MultipartFile.fromFile(videoPath)));

      // 添加其他数据
      if (data != null) {
        data.forEach((key, value) {
          formData.fields.add(MapEntry(key, value.toString()));
        });
      }

      options ??= Options(
        headers: {'Content-Type': 'multipart/form-data', 'Accept': 'application/json'},
        receiveTimeout: const Duration(seconds: 120), // 视频上传需要更长时间
        sendTimeout: const Duration(seconds: 120),
      );

      Response response = await _MyDio().dio!.post('$path', data: formData, queryParameters: queryParameters, options: options, onSendProgress: onSendProgress);

      if (showLoading) EasyLoading.dismiss();

      if (response.data is Map<String, dynamic>) {
        return ApiResponse.fromJson(response.data as Map<String, dynamic>, fromJsonT);
      } else {
        return ApiResponse<T>(success: true, data: response.data as T);
      }
    } on DioException catch (e) {
      if (showLoading) EasyLoading.dismiss();
      return ApiResponse<T>(success: false, message: e.response?.data?['message'] ?? e.message ?? "视频上传失败", code: e.response?.statusCode);
    } catch (e) {
      if (showLoading) EasyLoading.dismiss();
      EasyLoading.showError('视频上传发生意外错误: $e');
      return ApiResponse<T>(success: false, message: '视频上传发生意外错误: $e');
    }
  }

  Future<ApiResponse<T>> download<T>(String url, String path, {CancelToken? cancelToken, ProgressCallback? progressCallback}) async {
    ApiResponse<T>? result;
    Response response;
    try {
      Options option = Options(responseType: ResponseType.bytes, followRedirects: false);
      response = await _MyDio().dio!.download(url, path, cancelToken: cancelToken, options: option, onReceiveProgress: progressCallback);
      result = ApiResponse<T>(success: true);
    } catch (e) {
      result = ApiResponse<T>(success: false, message: e.toString());
    }

    return result;
  }
}
