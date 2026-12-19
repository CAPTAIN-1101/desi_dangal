import "package:desi_dangal/modules/select/select_controller.dart";
import "package:get/get.dart";

class SelectBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SelectController>(SelectController.new);
  }
}
