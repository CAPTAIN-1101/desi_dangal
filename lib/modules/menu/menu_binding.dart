import "package:desi_dangal/modules/menu/menu_controller.dart";
import "package:get/get.dart";

class MenuBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<MenuController>(MenuController.new);
  }
}
