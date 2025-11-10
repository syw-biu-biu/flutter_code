import 'dart:io';

import 'package:b2b2c_shop_flutter/utils/widget/my_net_image.dart';
import 'package:b2b2c_shop_flutter/utils/permission_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:dio/dio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

// 图片浏览
class GalleryPhotoViewWrapper extends StatefulWidget {
  GalleryPhotoViewWrapper({this.loadingBuilder, this.backgroundDecoration, this.minScale, this.maxScale, this.initialIndex = 0, required this.galleryItems, this.scrollDirection = Axis.horizontal})
    : pageController = PageController(initialPage: initialIndex);

  final LoadingBuilder? loadingBuilder;
  final BoxDecoration? backgroundDecoration;
  final dynamic minScale;
  final dynamic maxScale;
  final int initialIndex;
  final PageController pageController;
  final List<String> galleryItems;
  final Axis scrollDirection;

  @override
  State<StatefulWidget> createState() {
    return _GalleryPhotoViewWrapperState();
  }
}

class _GalleryPhotoViewWrapperState extends State<GalleryPhotoViewWrapper> {
  late int currentIndex = widget.initialIndex;

  void onPageChanged(int index) {
    setState(() {
      currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: widget.backgroundDecoration,
        constraints: BoxConstraints.expand(height: MediaQuery.of(context).size.height),
        child: Stack(
          alignment: Alignment.bottomRight,
          children: <Widget>[
            PhotoViewGallery.builder(
              scrollPhysics: const BouncingScrollPhysics(),
              builder: _buildItem,
              itemCount: widget.galleryItems.length,
              loadingBuilder: widget.loadingBuilder,
              backgroundDecoration: widget.backgroundDecoration,
              pageController: widget.pageController,
              onPageChanged: onPageChanged,
              scrollDirection: Axis.horizontal,
            ),

            Positioned(
              bottom: 120,
              left: 0,
              right: 0,
              child: Align(
                alignment: Alignment.center,
                child: InkWell(
                  onTap: () {
                    _saveImage(widget.galleryItems[currentIndex]);
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                    child: Text('保存图片', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 60.h,
              left: 0,
              child: InkWell(
                onTap: () {
                  Navigator.of(context).pop();
                },
                child: SizedBox(width: 60, height: 60, child: Icon(Icons.arrow_back_ios_new, color: Colors.white)),
              ),
            ),
            Positioned(
              bottom: 80,
              left: 0,
              right: 0,
              child: Text(
                "${currentIndex + 1}/${widget.galleryItems.length}",
                textAlign: TextAlign.center, // <-- text align center,
                style: const TextStyle(color: Colors.white, fontSize: 17.0, decoration: null),
              ),
            ),
          ],
        ),
      ),
    );
  }

  PhotoViewGalleryPageOptions _buildItem(BuildContext context, int index) {
    final String item = widget.galleryItems[index];
    return PhotoViewGalleryPageOptions.customChild(
      child: SizedBox(width: 300, height: 300, child: item.isURL ? MyNetImage(item) : Image.file(File(item))),
      childSize: const Size(300, 300),
      initialScale: PhotoViewComputedScale.contained,
      minScale: PhotoViewComputedScale.contained * (0.5 + index / 10),
      maxScale: PhotoViewComputedScale.covered * 4.1,
      heroAttributes: PhotoViewHeroAttributes(tag: index),
      onTapUp: (context, details, controllerValue) {
        Navigator.of(context).pop();
      },
    );
  }

  // 保存图片到相册
  Future<void> _saveImage(String imageUrl) async {
    try {
      // 检查存储权限
      bool hasPermission = await PermissionHelper.checkStoragePermission();
      if (!hasPermission) {
        return;
      }

      // 显示保存中提示
      EasyLoading.show(status: "正在保存图片...");

      if (imageUrl.isURL) {
        // 下载图片
        var response = await Dio().get(imageUrl, options: Options(responseType: ResponseType.bytes));
        final result = await ImageGallerySaverPlus.saveImage(response.data, quality: 100, name: "image_${DateTime.now().millisecondsSinceEpoch}");
        if (result['isSuccess'] == true) {
          EasyLoading.showSuccess("图片保存成功");
        } else {
          EasyLoading.showError("图片保存失败");
        }
      } else {
        // 保存本地图片
        final result = await ImageGallerySaverPlus.saveFile(imageUrl);
        if (result['isSuccess'] == true) {
          EasyLoading.showSuccess("图片保存成功");
        } else {
          EasyLoading.showError("图片保存失败");
        }
      }
    } catch (e) {
      EasyLoading.dismiss();
      print('保存图片失败: $e');
      EasyLoading.showError("保存失败");
    }
  }
}
