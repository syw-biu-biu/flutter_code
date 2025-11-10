import 'package:b2b2c_shop_flutter/utils/alert_chouse_image.dart';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

mixin ImagePickerMixin {
  String _pickedImagePath = '';
  String _pickedImageName = '';
  String get pickedImagePath => _pickedImagePath;
  String get pickedImageName => _pickedImageName;

  void pickImage({required Function(String? path, String? name, XFile? file) onImagePicked}) {
    Get.bottomSheet(
      AlertChouseImage(
        func: (imgs) {
          if (imgs.isNotEmpty) {
            // setState(() {
            XFile _file = imgs[0];
            _pickedImagePath = _file.path;
            _pickedImageName = _file.name;
            // });
            onImagePicked(_pickedImagePath, _pickedImageName, _file);
          } else {
            onImagePicked(null, null, null);
          }
        },
      ),
    );
  }
}
