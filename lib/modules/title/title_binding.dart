import "package:desi_dangal/modules/title/title_controller.dart";
import "package:get/get.dart";

class TitleBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<TitleController>(TitleController.new);
  }
}
