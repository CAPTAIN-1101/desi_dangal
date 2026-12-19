import "package:desi_dangal/modules/fight/fight_controller.dart";
import "package:get/get.dart";

class FightBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<FightController>(FightController.new);
  }
}
