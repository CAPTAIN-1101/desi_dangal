import "package:desi_dangal/app/bindings/initial_binding.dart";
import "package:desi_dangal/app/routes/app_pages.dart";
import "package:desi_dangal/app/routes/app_routes.dart";
import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/game/audio/audio_service.dart";
import "package:desi_dangal/shared/services/fight_orientation.dart";
import "package:desi_dangal/shared/services/storage_service.dart";
import "package:desi_dangal/shared/widgets/force_landscape.dart";
import "package:flutter/material.dart";
import "package:get/get.dart";
import 'package:flutter_web_plugins/url_strategy.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  // Local-only services: saved progress + procedural audio. No backend,
  // no account, nothing leaves the device.
  await Get.putAsync<StorageService>(
    () => StorageService().init(),
    permanent: true,
  );
  await Get.putAsync<AudioService>(
    () => AudioService().init(),
    permanent: true,
  );

  runApp(const DesiDangalApp());
}

class DesiDangalApp extends StatelessWidget {
  const DesiDangalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: "Desi Dangal — Gali Ka Champion",
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      initialRoute: AppRoutes.title,
      initialBinding: InitialBinding(),
      getPages: AppPages.pages,
      unknownRoute: AppPages.unknown,
      builder: (BuildContext context, Widget? child) =>
          ForceLandscape(
            enabled: FightOrientation.active,
            child: child ?? const SizedBox.shrink(),
          ),
    );
  }
}
