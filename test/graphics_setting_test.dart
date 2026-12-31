import "package:desi_dangal/shared/models/graphics_quality.dart";
import "package:desi_dangal/shared/services/storage_service.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("old installs (no saved quality) load as High", () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect((await StorageService().init()).graphicsQuality.value, GraphicsQuality.high);
  });

  test("a corrupt saved quality loads as High", () async {
    SharedPreferences.setMockInitialValues(<String, Object>{"dd_graphics_quality": "ultra"});
    expect((await StorageService().init()).graphicsQuality.value, GraphicsQuality.high);
  });

  test("choosing Low is saved and survives a restart", () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final StorageService s = await StorageService().init();
    await s.setGraphicsQuality(GraphicsQuality.low);
    expect(s.graphicsQuality.value, GraphicsQuality.low);
    expect((await SharedPreferences.getInstance()).getString("dd_graphics_quality"), "low");
    expect((await StorageService().init()).graphicsQuality.value, GraphicsQuality.low);
  });
}
