import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

/// Catálogo cerrado de iconos que la app persiste como `codePoint`.
///
/// En release, Flutter hace tree-shaking del font de iconos y **falla** si
/// encuentra instancias de `IconData` construidas con valores no constantes:
///
///   "This application cannot tree shake icons fonts. It has non-constant
///    instances of IconData at the following locations ..."
///
/// Por eso los mappers no reconstruyen el icono con `IconData(codePoint)`,
/// sino que lo buscan en este catálogo (el mismo que ofrecen los selectores de
/// la UI). Cualquier `codePoint` desconocido cae en [fallback].
class AppIcons {
  AppIcons._();

  /// Icono de respaldo para `codePoint` guardados por versiones anteriores o
  /// por otro cliente.
  static const IconData fallback = TablerIcons.help_circle;

  /// Iconos disponibles para cuentas.
  static const List<IconData> accountIcons = [
    TablerIcons.building_bank,
    TablerIcons.cash,
    TablerIcons.credit_card,
  ];

  /// Iconos disponibles para categorías (los mismos que muestra el selector).
  static const List<IconData> categoryIcons = [
    TablerIcons.shopping_cart,
    TablerIcons.shopping_bag,
    TablerIcons.home,
    TablerIcons.car,
    TablerIcons.heart,
    TablerIcons.device_gamepad_2,
    TablerIcons.coffee,
    TablerIcons.leaf,
    TablerIcons.plane,
    TablerIcons.cash,
    TablerIcons.school,
    TablerIcons.shirt,
    TablerIcons.bus,
    TablerIcons.tools,
    TablerIcons.gift,
    TablerIcons.moneybag,
    TablerIcons.building_community,
    TablerIcons.candle,
    TablerIcons.beach,
    TablerIcons.bottle,
    TablerIcons.pills,
    TablerIcons.palette,
    TablerIcons.building_store,
    TablerIcons.bulb,
    TablerIcons.gas_station,
    TablerIcons.briefcase,
    TablerIcons.network,
    TablerIcons.credit_card,
    TablerIcons.pig_money,
    TablerIcons.wallet,
    TablerIcons.wallet_off,
    TablerIcons.coin,
    TablerIcons.coins,
    TablerIcons.receipt,
    TablerIcons.receipt_tax,
    TablerIcons.report_money,
    TablerIcons.chart_bar,
    TablerIcons.chart_pie,
    TablerIcons.chart_line,
    TablerIcons.trending_up,
    TablerIcons.trending_down,
    TablerIcons.calculator,
    TablerIcons.percentage,
    TablerIcons.building_bank,
    TablerIcons.users,
    TablerIcons.user_heart,
    TablerIcons.baby_carriage,
    TablerIcons.dog,
    TablerIcons.cat,
    TablerIcons.stethoscope,
    TablerIcons.medicine_syrup,
    TablerIcons.dental,
    TablerIcons.ambulance,
    TablerIcons.flame,
    TablerIcons.bolt,
    TablerIcons.device_tv,
    TablerIcons.wifi,
    TablerIcons.phone,
    TablerIcons.devices_pc,
    TablerIcons.smart_home,
    TablerIcons.router,
    TablerIcons.movie,
    TablerIcons.music,
    TablerIcons.book,
    TablerIcons.run,
    TablerIcons.barbell,
    TablerIcons.basket,
    TablerIcons.chef_hat,
    TablerIcons.tools_kitchen_2,
    TablerIcons.ice_cream_2,
    TablerIcons.pizza,
    TablerIcons.apple,
    TablerIcons.salad,
    TablerIcons.train,
    TablerIcons.bike,
    TablerIcons.motorbike,
    TablerIcons.map_pin,
    TablerIcons.package,
    TablerIcons.box,
    TablerIcons.clipboard_list,
    TablerIcons.calendar_month,
    TablerIcons.clock,
    TablerIcons.alarm,
    TablerIcons.camera,
    TablerIcons.device_mobile,
    TablerIcons.sofa,
    TablerIcons.wash_machine,
    TablerIcons.air_conditioning,
    TablerIcons.paint,
    TablerIcons.hammer,
    TablerIcons.brand_apple,
    TablerIcons.brand_spotify,
    TablerIcons.brand_netflix,
    TablerIcons.brand_amazon,
    TablerIcons.brand_paypal,
    TablerIcons.brand_visa,
    TablerIcons.brand_mastercard,
    TablerIcons.brand_tether,
  ];

  static final Map<int, IconData> _byCodePoint = {
    for (final icon in [...accountIcons, ...categoryIcons]) icon.codePoint: icon,
  };

  /// Devuelve la instancia `const` correspondiente al [codePoint] guardado.
  static IconData fromCodePoint(int? codePoint) {
    if (codePoint == null) {
      return fallback;
    }
    return _byCodePoint[codePoint] ?? fallback;
  }
}
