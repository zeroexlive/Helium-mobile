import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Provided design-kit assets (assets/icons/*.svg, assets/images/*.png).
///
/// PNGs are materialized at build time from tool/assets_b64/*.png.b64
/// by tool/materialize_assets.py; the kit's invoice-qr-sample.png is
/// deliberately excluded (fictional sample data).

/// Kit SVG names for [KitIcon] (`assets/icons/<name>.svg`).
abstract final class KitIcons {
  static const String arrow = 'arrow';
  static const String back = 'back';
  static const String background = 'background';
  static const String bank = 'bank';
  static const String bell = 'bell';
  static const String book = 'book';
  static const String box = 'box';
  static const String building = 'building';
  static const String calendar = 'calendar';
  static const String cart = 'cart';
  static const String chart = 'chart';
  static const String check = 'check';
  static const String chevron = 'chevron';
  static const String close = 'close';
  static const String dashboard = 'dashboard';
  static const String download = 'download';
  static const String edit = 'edit';
  static const String eye = 'eye';
  static const String flash = 'flash';
  static const String folder = 'folder';
  static const String help = 'help';
  static const String illustration = 'illustration';
  static const String info = 'info';
  static const String key = 'key';
  static const String lock = 'lock';
  static const String moon = 'moon';
  static const String more = 'more';
  static const String pdf = 'pdf';
  static const String plus = 'plus';
  static const String print = 'print';
  static const String qr = 'qr';
  static const String receipt = 'receipt';
  static const String returnIcon = 'return';
  static const String scan = 'scan';
  static const String search = 'search';
  static const String settings = 'settings';
  static const String share = 'share';
  static const String shield = 'shield';
  static const String user = 'user';
  static const String users = 'users';
  static const String wallet = 'wallet';
}

/// Kit PNG names for [KitImage] (`assets/images/<name>.png`).
abstract final class KitImages {
  static const String appIcon256 = 'app-icon-256';
  static const String boxes = 'boxes';
  static const String calculator = 'calculator';
  static const String chartBoard = 'chart-board';
  static const String coins = 'coins';
  static const String heliumMark = 'helium-mark';
  static const String heliumOriginalLogo = 'helium-original-logo';
  static const String plant = 'plant';
  static const String receiptSuccess = 'receipt-success';
  static const String welcomeIllustration = 'welcome-illustration';
}

/// A provided kit SVG icon. With [color] set, the artwork is tinted
/// via a srcIn colour filter; without it, the kit colours are kept
/// (use that for background/illustration).
class KitIcon extends StatelessWidget {
  const KitIcon(this.name, {super.key, this.size = 24, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/icons/$name.svg',
      width: size,
      height: size,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color!, BlendMode.srcIn),
    );
  }
}

/// A provided kit PNG image (`assets/images/<name>.png`).
class KitImage extends StatelessWidget {
  const KitImage(this.name, {super.key, this.width, this.height, this.fit});

  final String name;
  final double? width;
  final double? height;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/$name.png',
      width: width,
      height: height,
      fit: fit,
    );
  }
}
