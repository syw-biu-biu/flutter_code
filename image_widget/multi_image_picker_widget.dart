import 'package:b2b2c_shop_flutter/utils/mixins/image_picker_mixin.dart';
import 'package:b2b2c_shop_flutter/utils/mixins/multi_image_picker_mixin.dart';
import 'package:b2b2c_shop_flutter/utils/shared_exports.dart';
import 'package:b2b2c_shop_flutter/utils/widget/my_gallery_photoview_Wrapper.dart';
import 'package:b2b2c_shop_flutter/utils/widget/my_net_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get_connect/http/src/utils/utils.dart';
import 'package:image_picker/image_picker.dart';

import 'dart:io'; // Import dart:io for File
import 'package:path/path.dart' as path;
import 'package:video_player/video_player.dart';

import 'permission_helper.dart';

class MultiImagePickerWidget extends StatefulWidget {
  final ValueChanged<List<XFile>>? onImagesPicked;
  final void Function(List<XFile> images, bool isVideo)? onMultiPicked;
  final int maxImages;
  final String? title;
  final List<String>? initialImages; // 统一的初始图片数组，支持网络URL和本地路径
  final ValueChanged<String>? onImageDeleted; // 统一的图片删除回调
  final ValueChanged<int>? onImageDeletedByIndex; // 基于索引的图片删除回调
  final bool pickVideo;

  const MultiImagePickerWidget({
    this.pickVideo = false,
    super.key,
    this.onImagesPicked,
    this.title,
    this.onMultiPicked,
    this.maxImages = 9,
    this.initialImages, // 统一的初始图片数组
    this.onImageDeleted, // 统一的删除回调
    this.onImageDeletedByIndex, // 基于索引的删除回调
  });

  @override
  _MultiImagePickerWidgetState createState() => _MultiImagePickerWidgetState();
}

class _MultiImagePickerWidgetState extends State<MultiImagePickerWidget> with MultiImagePickerMixin, ImagePickerMixin {
  List<XFile> _pickedImages = [];
  final Map<String, VideoPlayerController> _videoControllers = {};
  bool isSelectVideo = false;

  @override
  void initState() {
    super.initState();
    _initializeImages();
  }

  // 统一初始化图片，自动判断是网络URL还是本地路径
  void _initializeImages() {
    _pickedImages.clear();
    for (String imagePath in widget.initialImages ?? []) {
      _pickedImages.add(XFile(imagePath));
    }
  }

  @override
  void didUpdateWidget(MultiImagePickerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 当初始图片数据更新时，重新初始化
    if (widget.initialImages != oldWidget.initialImages) {
      _initializeImages();
    }
  }

  Future<void> _pickImages() async {


    bool isGranted = await PermissionHelper.checkPhotosPermission();
    if (!isGranted) {
      return;
    }
    if (widget.pickVideo) {
      // 视频和图片选择模式
      await _showPickDialog();
    } else {
      await _pickMultiImage();
      // pickImage(
      //   onImagePicked: (path, name, file) {
      //     final totalImages = _pickedImages.length + _networkImages.length;
      //     if (totalImages >= widget.maxImages) {
      //       EasyLoading.showToast('最多只能选择${widget.maxImages}张图片');
      //       return;
      //     }

      //     // final remainingImages = widget.maxImages - totalImages;

      //     // if (pickedFiles.isNotEmpty) {
      //     setState(() {
      //       _pickedImages.add(file!);
      //     });
      //     if (widget.onImagesPicked != null) {
      //       widget.onImagesPicked!(_pickedImages);
      //     }
      //     if (widget.onMultiPicked != null) {
      //       widget.onMultiPicked!(_pickedImages, false);
      //     }
      //     // }
      // }
      // );
    }
  }

  Future<void> _showPickDialog() async {
    // final bool hasMedia = _pickedImages.isNotEmpty || _networkImages.isNotEmpty;
    final theme = Theme.of(context);
    // ignore: use_build_context_synchronously
    await showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: Text('上传图片或视频', style: TextStyle(fontSize: 17)),
          // content: Text(content, style: TextStyle(fontSize: 15)), // 显示的内容，这里可以是一个Widget或者一个String,
          actions: [
            CupertinoDialogAction(
              onPressed: () {
                Navigator.pop(context);
                _pickVideo();
              },
              child: Text('上传视频', style: TextStyle(color: theme.c666)),
            ),
            CupertinoDialogAction(
              onPressed: () {
                Navigator.pop(context);
                _pickMultiImage();
              },
              child: Text('上传图片', style: TextStyle(color: theme.primaryColor)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickVideo() async {
    final pickedFile = await pickVideo();
    if (pickedFile != null) {
      _initializeVideoController(pickedFile);
      setState(() {
        isSelectVideo = true;
        _pickedImages.clear();
        _pickedImages.add(pickedFile);
      });
      if (widget.onMultiPicked != null) {
        widget.onMultiPicked!(_pickedImages, true);
      }
    }
  }

  Future<void> _pickMultiImage() async {
    final totalImages = _pickedImages.length;
    if (totalImages >= widget.maxImages) {
      EasyLoading.showToast('最多只能选择${widget.maxImages}张图片');
      return;
    }

    final remainingImages = widget.maxImages - totalImages;
    final pickedFiles = await pickMultiImage(maxImages: remainingImages);
    if (pickedFiles.isNotEmpty) {
      setState(() {
        _pickedImages.addAll(pickedFiles);
      });
      if (widget.onImagesPicked != null) {
        widget.onImagesPicked!(_pickedImages);
      }
      if (widget.onMultiPicked != null) {
        widget.onMultiPicked!(_pickedImages, false);
      }
    }
  }

  void _removePickedImage(int index) {
    final file = _pickedImages[index];
    if (_videoControllers.containsKey(file.path)) {
      _videoControllers[file.path]?.dispose();
      _videoControllers.remove(file.path);
    }
    setState(() {
      _pickedImages.removeAt(index);
      if (_pickedImages.isEmpty) {
        isSelectVideo = false;
      }
    });

    if (widget.onMultiPicked != null) {
      widget.onMultiPicked!(_pickedImages, isSelectVideo);
    }
    if (widget.onImagesPicked != null) {
      widget.onImagesPicked!(_pickedImages);
    }
  }

  void _previewImage(int index) {
    Get.to(
      () => GalleryPhotoViewWrapper(
        galleryItems: _pickedImages.map((e) => e.path).toList(),
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        initialIndex: index,
        scrollDirection: Axis.vertical,
      ),
    );
  }

  // 替换指定索引的图片
  Future<void> _replaceImage(int index) async {
    if (widget.pickVideo) {
      // 如果支持视频，显示选择对话框
      await _showReplaceDialog(index);
    } else {
      // 只选择图片
      await _replaceSingleImage(index);
    }
  }

  // 显示替换选择对话框
  Future<void> _showReplaceDialog(int index) async {
    final theme = Theme.of(context);
    await showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: Text('替换媒体文件', style: TextStyle(fontSize: 17)),
          actions: [
            CupertinoDialogAction(
              onPressed: () {
                Navigator.pop(context);
                _replaceWithVideo(index);
              },
              child: Text('替换为视频', style: TextStyle(color: theme.c666)),
            ),
            CupertinoDialogAction(
              onPressed: () {
                Navigator.pop(context);
                _replaceSingleImage(index);
              },
              child: Text('替换为图片', style: TextStyle(color: theme.primaryColor)),
            ),
          ],
        );
      },
    );
  }

  // 替换为单张图片
  Future<void> _replaceSingleImage(int index) async {
    final pickedFiles = await pickMultiImage(maxImages: 1);
    final pickedFile = pickedFiles.isNotEmpty ? pickedFiles.first : null;
    if (pickedFile != null) {
      // 清理旧的视频控制器（如果存在）
      final oldFile = _pickedImages[index];
      if (_videoControllers.containsKey(oldFile.path)) {
        _videoControllers[oldFile.path]?.dispose();
        _videoControllers.remove(oldFile.path);
      }

      setState(() {
        _pickedImages[index] = pickedFile;
        isSelectVideo = false; // 替换为图片时，重置视频状态
      });

      if (widget.onImagesPicked != null) {
        widget.onImagesPicked!(_pickedImages);
      }
      if (widget.onMultiPicked != null) {
        widget.onMultiPicked!(_pickedImages, false);
      }
    }
  }

  // 替换为视频
  Future<void> _replaceWithVideo(int index) async {
    final pickedFile = await pickVideo();
    if (pickedFile != null) {
      // 清理旧的视频控制器（如果存在）
      final oldFile = _pickedImages[index];
      if (_videoControllers.containsKey(oldFile.path)) {
        _videoControllers[oldFile.path]?.dispose();
        _videoControllers.remove(oldFile.path);
      }

      _initializeVideoController(pickedFile);
      setState(() {
        isSelectVideo = true;
        _pickedImages.clear(); // 视频模式下清空其他文件
        _pickedImages.add(pickedFile);
      });

      if (widget.onMultiPicked != null) {
        widget.onMultiPicked!(_pickedImages, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalImages = _pickedImages.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        widget.title != null
            ? Padding(
              padding: EdgeInsets.only(bottom: 10.h),
              child: Text(widget.title!, style: TextStyle(fontSize: 14.sp, color: theme.c333333)),
            )
            : SizedBox.shrink(),

        LayoutBuilder(
          // 使用 LayoutBuilder 获取可用宽度
          builder: (context, constraints) {
            final double availableWidth = constraints.maxWidth;
            final double spacing = 10.w; // 图片间的固定间距
            final int itemsPerRow = 4; // 每行显示的图片数量
            // 计算单张图片的宽度，确保为正值
            final double itemWidth =
                (availableWidth - (spacing * (itemsPerRow - 1))) / itemsPerRow > 0
                    ? (availableWidth - (spacing * (itemsPerRow - 1))) / itemsPerRow
                    : 80.w; // 如果计算结果小于等于0，则使用默认宽度，防止布局错误
            final double itemHeight = itemWidth; // 可以让高度等于宽度，保持正方形

            return Wrap(
              spacing: spacing,
              runSpacing: 10.h,
              children: [
                // 显示本地选择的图片或视频
                ..._pickedImages.asMap().entries.map((entry) {
                  int index = entry.key;
                  XFile file = entry.value;
                  bool isVideo = file.path.isVideoUrl;
                  return Stack(
                    children: [
                      GestureDetector(
                        onTap: () => isVideo ? _replaceImage(index) : _previewImage(index),
                        child: Container(
                          width: itemWidth,
                          height: itemHeight,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8.r),
                            child:
                                isVideo
                                    ? GestureDetector(
                                      onTap: () {
                                        // Navigator.push(
                                        //   context,
                                        //   MaterialPageRoute(builder: (context) => VideoPlayerPage(videoPath: file.path)),
                                        // );
                                      },
                                      child:
                                          _videoControllers[file.path] != null &&
                                                  _videoControllers[file.path]!.value.isInitialized
                                              ? AspectRatio(
                                                aspectRatio: _videoControllers[file.path]!.value.aspectRatio,
                                                child: VideoPlayer(_videoControllers[file.path]!),
                                              )
                                              : Container(
                                                color: Colors.black,
                                                child: const Center(child: CircularProgressIndicator()),
                                              ),
                                    )
                                    : file.path.isNetworkUrl
                                    ? MyNetImage(file.path)
                                    : Image.file(File(file.path), fit: BoxFit.cover),
                          ),
                        ),
                      ),

                      // 删除图标
                      Positioned(
                        right: 0,
                        top: 0,
                        child: GestureDetector(
                          onTap: () => _removePickedImage(index),
                          child: Container(
                            decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                            child: Icon(Icons.close, color: Colors.white, size: 16.w),
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
                // 添加图片的按钮
                if (isShowAddButton(totalImages))
                  GestureDetector(
                    onTap: _pickImages,
                    child: Container(
                      width: itemWidth, // 使用计算后的宽度
                      height: itemHeight, // 使用计算后的高度
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.camera_alt_outlined,
                            size: itemWidth * 0.35,
                            color: Theme.of(context).hintColor,
                          ), // 图标大小也自适应一下
                          SizedBox(height: 4.h),
                          Text(
                            '上传图片',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor),
                            textAlign: TextAlign.center, // 确保文字居中
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  bool isShowAddButton(int totalImages) {
    if (!widget.pickVideo && totalImages < widget.maxImages) {
      return true;
    }
    if (widget.pickVideo) {
      if (isSelectVideo && totalImages < 1) {
        return true;
      }

      if (!isSelectVideo && totalImages < widget.maxImages) {
        return true;
      }
    }
    return false;
  }

  void _initializeVideoController(XFile file) {
    final controller = VideoPlayerController.file(File(file.path));
    _videoControllers[file.path] = controller;
    controller.initialize().then((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    for (final controller in _videoControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }
}
