import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import '../permission_helper.dart';

mixin MultiImagePickerMixin<T extends StatefulWidget> on State<T> {
  final ImagePicker _picker = ImagePicker();

  final ImagePickerPlatform _pickerAndroid = ImagePickerPlatform.instance;

  Future<List<XFile>> pickMultiImage({int maxImages = 4}) async {
    bool isGranted = await PermissionHelper.checkPhotosPermission();
    if (!isGranted) {
      return [];
    }
    try {
      // 当只需要选择一张图片时，使用 pickImage 避免报错
      if (maxImages == 1) {
        final XFile? pickedFile = await _picker.pickImage(
          source: ImageSource.gallery,
          maxHeight: 1000,
          maxWidth: 1000,
        );
        return pickedFile != null ? [pickedFile] : [];
      } else {
        if (Platform.isAndroid) {
          final List<XFile> pickedFiles = await _pickerAndroid
              .getMultiImageWithOptions(
                options: MultiImagePickerOptions(
                  // imageOptions: ImageOptions(maxHeight: 1000, maxWidth: 1000),
                  limit: maxImages,
                ),
              );
          return pickedFiles;
        } else {
          final List<XFile> pickedFiles = await _picker.pickMultiImage(
            // maxHeight: 1000,
            // maxWidth: 1000,
            limit: maxImages,
          );
          // Optionally limit the number of selected images
          if (pickedFiles.length > maxImages) {
            return pickedFiles.sublist(0, maxImages);
          } else {
            return pickedFiles;
          }
        }
      }
    } catch (e) {
      debugPrint('Error picking images: $e');
      return [];
    }
  }

  Future<XFile?> pickVideo() async {
    bool isGranted = await PermissionHelper.checkPhotosPermission();
    if (!isGranted) {
      return null;
    }
    try {
      final XFile? pickedFile = await _picker.pickVideo(
        source: ImageSource.gallery,
      );
      return pickedFile;
    } catch (e) {
      debugPrint('Error picking video: $e');
      return null;
    }
  }
}
