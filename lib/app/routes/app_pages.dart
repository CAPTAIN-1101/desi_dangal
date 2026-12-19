import "package:desi_dangal/app/routes/app_routes.dart";
import "package:desi_dangal/modules/fight/fight_binding.dart";
import "package:desi_dangal/modules/fight/fight_view.dart";
import "package:desi_dangal/modules/help/help_binding.dart";
import "package:desi_dangal/modules/help/help_view.dart";
import "package:desi_dangal/modules/menu/menu_binding.dart";
import "package:desi_dangal/modules/menu/menu_view.dart";
import "package:desi_dangal/modules/result/result_binding.dart";
import "package:desi_dangal/modules/result/result_view.dart";
import "package:desi_dangal/modules/select/select_binding.dart";
import "package:desi_dangal/modules/select/select_view.dart";
import "package:desi_dangal/modules/settings/settings_binding.dart";
import "package:desi_dangal/modules/settings/settings_view.dart";
import "package:desi_dangal/modules/title/title_binding.dart";
import "package:desi_dangal/modules/title/title_view.dart";
import "package:get/get.dart";

abstract final class AppPages {
  static final List<GetPage<dynamic>> pages = <GetPage<dynamic>>[
    GetPage<dynamic>(
      name: AppRoutes.title,
      page: () => const TitleView(),
      binding: TitleBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.menu,
      page: () => const MenuView(),
      binding: MenuBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.select,
      page: () => const SelectView(),
      binding: SelectBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.fight,
      page: () => const FightView(),
      binding: FightBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.result,
      page: () => const ResultView(),
      binding: ResultBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.settings,
      page: () => const SettingsView(),
      binding: SettingsBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.help,
      page: () => const HelpView(),
      binding: HelpBinding(),
    ),
  ];

  /// Unknown routes land back on the title screen.
  static final GetPage<dynamic> unknown = GetPage<dynamic>(
    name: "/not-found",
    page: () => const TitleView(),
    binding: TitleBinding(),
  );
}
