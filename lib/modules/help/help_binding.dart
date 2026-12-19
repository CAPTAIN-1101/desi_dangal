import "package:desi_dangal/modules/help/help_controller.dart";
import "package:get/get.dart";

class HelpBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HelpController>(HelpController.new);
  }
}
