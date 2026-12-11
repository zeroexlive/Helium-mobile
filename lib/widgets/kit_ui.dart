import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'kit_assets.dart';

/// Flutter mirror of the Finance Edition v3 kit's CSS primitives
/// (style.css, assets/tokens.json).
/// Every screen in pages/*.html is built from these classes, so each
/// screen is translated 1:1 into these widgets:
///
///  header            -> KitHeader (logo · centered h1 · round back button)
///  main              -> KitPage body (padding 12/16, bottom 104 for nav)
///  section           -> KitSection (white, radius 23, soft shadow, pad 16)
///  h2                -> KitSection.title / KitSectionHead
///  .hero             -> KitHero (mint, radius 28, text + image)
///  .roundtiles       -> KitRoundTiles (5 cols, 58dp white circles)
///  .tiles            -> KitTiles (4 cols, white radius 20 cards)
///  .metrics          -> KitMetrics (2 cols, tinted cards)
///  .record           -> KitRecord (b + small left, strong status, chevron)
///  .kv               -> KitKV (small label · value, 12sp)
///  .chips            -> KitChips
///  .btn / .primary   -> KitButton (48dp, radius 20)
///  .pair             -> KitPair (two equal columns)
///  label+input       -> KitField / KitSelect
///  input.search      -> KitSearch (pill, radius 32)
///  .notice           -> KitNotice (mint, radius 17)
///  .brand            -> KitBrand (76dp mark, 32sp "Helium", subtitle)
///  .progress         -> KitProgress (6dp)
///  h2.big / p        -> KitBigTitle / KitParagraph
///  .scanner          -> KitScannerFrame (dark radius 24, green frame)
///  .paper            -> KitPaper (invoice paper)
///  .nav              -> KitBottomNav
abstract final class Kit {
  // Finance Edition v3 tokens (assets/tokens.json + style.css).
  static const bg = Color(0xFFFFFFFF);
  static const canvas = Color(0xFFF5F6F5);
  static const surface = Colors.white;
  static const text = Color(0xFF152820);
  static const muted = Color(0xFF63756A);
  static const small = Color(0xFF63756A);
  static const green = Color(0xFF087A43);
  static const greenDeep = Color(0xFF064E3B);
  static const lime = Color(0xFFDDF5B5);
  static const mint = Color(0xFFE6F5EB);
  static const expense = Color(0xFFF07865);
  static const notice = Color(0xFFE6F5EB);
  static const chipFirst = lime;
  static const chipBg = Color(0xFFF3F5F3);
  static const chipBorder = Color(0xFFE7ECE8);
  static const chipText = Color(0xFF40584A);
  static const border = Color(0xFFDFE7E1);
  static const sectionBorder = Color(0xFFE6EBE7);
  static const headerBorder = Color(0xFFE4EAE5);
  static const inputBorder = Color(0xFFDFE6E0);
  static const line = Color(0xFFEDF0ED);
  static const itemLine = Color(0xFFE6EBE7);
  static const inputFill = Color(0xFFF8FAF8);
  static const searchFill = Color(0xFFF3F5F3);
  static const navActive = lime;
  static const navBorder = Color(0xFFE9EDE9);
  static const shadow = Color(0x10234B33);
  static const metricColors = [
    Color(0xFFF5F8F5),
    Color(0xFFFFF3EB),
    Color(0xFFF2F5E7),
    Color(0xFFEFF5FA),
  ];
  static const tileColors = [
    Color(0xFFF1F7F2),
    Color(0xFFF6F5EB),
    Color(0xFFEDF3FA),
  ];
  static const bubbleColors = [
    Color(0xFFE6F5EB),
    Color(0xFFFFF0E7),
    Color(0xFFEFF4DB),
    Color(0xFFE9F1FA),
    Color(0xFFE6F5EB),
  ];
  // dark
  static const dBg = Color(0xFF14211B);
  static const dSurface = Color(0xFF1F3026);
  static const dHeader = Color(0xFF1F3026);
  static const dBorder = Color(0xFF35483A);
  static const dInput = Color(0xFF293D30);
  static const dInputBorder = Color(0xFF3C5544);
  static const dText = Color(0xFFE8F2EB);
  static const dMuted = Color(0xFFB3C4B9);
  static const dHero = Color(0xFF254A35);
  static const dNotice = Color(0xFF254A35);
  static const dNoticeText = Color(0xFFE8F2EB);

  static bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
  static Color surfaceOf(BuildContext c) => dark(c) ? dSurface : surface;
  static Color textOf(BuildContext c) => dark(c) ? dText : text;
  static Color mutedOf(BuildContext c) => dark(c) ? dMuted : small;
  static Color greenOf(BuildContext c) =>
      dark(c) ? const Color(0xFF9AE4AC) : green;

  /// v3 surfaces are flat (1px hairline borders, no drop shadow).
  static const softShadow = <BoxShadow>[];
}

/// `header`: logo (start), centered title, round back control (end).
/// Set [backFirst] for pages whose markup puts the back control first
/// (scan screens).
class KitHeader extends StatelessWidget implements PreferredSizeWidget {
  const KitHeader({
    super.key,
    required this.title,
    this.onBack,
    this.showBack = true,
    this.showLogo = true,
    this.backFirst = false,
    this.trailing,
    this.titleFirst = false,
    this.action,
  });

  /// Dashboard header: `h1` first, then the logo and [action].
  final bool titleFirst;
  final Widget? action;

  final String title;
  final VoidCallback? onBack;
  final bool showBack;
  final bool showLogo;
  final bool backFirst;
  final Widget? trailing;

  @override
  Size get preferredSize => const Size.fromHeight(76);

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final logo = showLogo
        ? const SizedBox(
            width: 32,
            height: 32,
            child: KitImage('helium-mark', fit: BoxFit.contain),
          )
        : const SizedBox(width: 0);
    final back = showBack
        ? SizedBox(
            width: 44,
            height: 44,
            child: Material(
              color: dark ? Kit.dSurface : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: dark ? Kit.dBorder : Kit.headerBorder),
              ),
              child: InkWell(
                key: const Key('header.back'),
                borderRadius: BorderRadius.circular(16),
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
                child: Center(
                  child: Semantics(
                    label: Directionality.of(context) == TextDirection.rtl
                        ? 'بازگشت'
                        : 'Back',
                    button: true,
                    child: KitIcon(
                      'back',
                      size: 22,
                      color: dark ? Kit.dText : Kit.green,
                    ),
                  ),
                ),
              ),
            ),
          )
        : const SizedBox(width: 44, height: 44);
    final titleW = Expanded(
      child: Text(
        title,
        textAlign: TextAlign.start,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Kit.textOf(context),
        ),
      ),
    );
    return Material(
      color: dark ? Kit.dHeader : Colors.white,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 76,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            child: Row(
              children: titleFirst
                  ? [
                      titleW,
                      const SizedBox(width: 12),
                      logo,
                      if (action != null) ...[
                        const SizedBox(width: 12),
                        action!,
                      ],
                    ]
                  : backFirst
                  ? [
                      back,
                      const SizedBox(width: 12),
                      titleW,
                      const SizedBox(width: 12),
                      trailing ?? logo,
                    ]
                  : [
                      trailing ?? logo,
                      const SizedBox(width: 12),
                      titleW,
                      const SizedBox(width: 12),
                      back,
                    ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `header a`: 44dp square outlined control (e.g. the dashboard bell).
class KitHeaderButton extends StatelessWidget {
  const KitHeaderButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });
  final String icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return SizedBox(
      width: 44,
      height: 44,
      child: Material(
        color: dark ? Kit.dSurface : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: dark ? Kit.dBorder : Kit.headerBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Semantics(
            label: label,
            button: true,
            child: Center(child: KitIcon(icon, size: 22)),
          ),
        ),
      ),
    );
  }
}

/// A full kit page: header + scrolling `main` (+ optional nav).
/// [children] are laid out in a column with the kit's main padding.
class KitPage extends StatelessWidget {
  const KitPage({
    super.key,
    this.title,
    required this.children,
    this.onBack,
    this.showBack = true,
    this.backFirst = false,
    this.headerTrailing,
    this.bottomNav,
    this.bottomBar,
    this.floating,
    this.controller,
    this.titleFirst = false,
    this.headerAction,
  });

  final bool titleFirst;
  final Widget? headerAction;

  /// Null hides the header (onboarding pages have no header).
  final String? title;
  final List<Widget> children;
  final VoidCallback? onBack;
  final bool showBack;
  final bool backFirst;
  final Widget? headerTrailing;
  final Widget? bottomNav;

  /// Pinned bar above the IME (primary action), if any.
  final Widget? bottomBar;
  final Widget? floating;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return Scaffold(
      backgroundColor: dark ? Kit.dBg : Kit.bg,
      appBar: title == null
          ? null
          : KitHeader(
              title: title!,
              onBack: onBack,
              showBack: showBack,
              backFirst: backFirst,
              trailing: headerTrailing,
              titleFirst: titleFirst,
              action: headerAction,
            ),
      body: SafeArea(
        top: title == null,
        bottom: false,
        child: ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(22, 4, 22, bottomNav != null ? 24 : 32),
          children: children,
        ),
      ),
      floatingActionButton: floating,
      bottomNavigationBar: bottomBar != null
          ? SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  4,
                  16,
                  4 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: bottomBar,
              ),
            )
          : bottomNav,
    );
  }
}

/// `section`
class KitSection extends StatelessWidget {
  const KitSection({
    super.key,
    this.title,
    required this.children,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.titleTrailing,
  });

  final String? title;
  final List<Widget> children;
  final Color? color;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Widget? titleTrailing;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null && title!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(child: KitH2(title!)),
                  ?titleTrailing,
                ],
              ),
            ),
          ...children,
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: color ?? (dark ? Kit.dSurface : Kit.surface),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: dark ? Kit.dBorder : Kit.sectionBorder),
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: content,
              ),
            ),
    );
  }
}

/// `h2` (17sp bold).
class KitH2 extends StatelessWidget {
  const KitH2(this.text, {super.key, this.size = 17});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Vazirmatn',
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: Kit.textOf(context),
    ),
  );
}

/// `.sectionhead`: h2 with a small green link at the end.
class KitSectionHead extends StatelessWidget {
  const KitSectionHead(
    this.title, {
    super.key,
    this.action,
    this.onAction,
    this.actionKey,
  });
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Row(
      children: [
        Expanded(child: KitH2(title)),
        if (action != null)
          InkWell(
            key: actionKey,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Text(
                action!,
                style: TextStyle(fontSize: 12, color: Kit.greenOf(context)),
              ),
            ),
          ),
      ],
    ),
  );
}

/// `.hero`: mint card, text column + image (48% width).
class KitHero extends StatelessWidget {
  const KitHero({
    super.key,
    required this.title,
    this.kicker,
    this.subtitle,
    this.image,
  });
  final String title;
  final String? kicker;
  final String? subtitle;
  final String? image;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: dark ? Kit.dHero : Kit.lime,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 58,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (kicker != null)
                  Text(
                    kicker!,
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: dark ? Kit.dText : Kit.text,
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: dark ? Kit.dText : Kit.text,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: dark
                          ? const Color(0xFFC0DACA)
                          : const Color(0xFF526C49),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (image != null) ...[
            const SizedBox(width: 10),
            Expanded(
              flex: 42,
              child: image!.endsWith('.svg')
                  ? KitIcon(image!.replaceAll('.svg', ''), size: 120)
                  : KitImage(image!, fit: BoxFit.contain),
            ),
          ],
        ],
      ),
    );
  }
}

class KitTileItem {
  const KitTileItem(this.label, this.icon, this.onTap, {this.key});
  final String label;
  final String icon;
  final VoidCallback? onTap;
  final Key? key;
}

/// `.roundtiles`: up to 5 tinted 48dp rounded squares with labels.
class KitRoundTiles extends StatelessWidget {
  const KitRoundTiles(this.items, {super.key});
  final List<KitTileItem> items;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: InkWell(
                key: items[i].key,
                onTap: items[i].onTap,
                borderRadius: BorderRadius.circular(15),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: dark
                            ? Kit.dInput
                            : Kit.bubbleColors[i % Kit.bubbleColors.length],
                        borderRadius: BorderRadius.circular(15),
                        border: dark
                            ? Border.all(color: Kit.dInputBorder)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: KitIcon(items[i].icon, size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      items[i].label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: Kit.textOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          for (var i = items.length; i < 5; i++) const Spacer(),
        ],
      ),
    );
  }
}

/// Background of the i-th `.tiles` card (CSS nth-child, 1-based; the
/// 3n rule is declared last so it wins over 2n).
Color kitTileColor(int i) {
  final n = i + 1;
  if (n % 3 == 0) return Kit.tileColors[2];
  if (n % 2 == 0) return Kit.tileColors[1];
  return Kit.tileColors[0];
}

/// `.tiles`: 4-column tinted cards (radius 14), icon over label.
class KitTiles extends StatelessWidget {
  const KitTiles(this.items, {super.key, this.columns = 4});
  final List<KitTileItem> items;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GridView.count(
        crossAxisCount: columns,
        mainAxisSpacing: 9,
        crossAxisSpacing: 9,
        shrinkWrap: true,
        childAspectRatio: 0.92,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < items.length; i++)
            Material(
              color: dark ? Kit.dInput : kitTileColor(i),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: dark
                    ? const BorderSide(color: Kit.dInputBorder)
                    : BorderSide.none,
              ),
              child: InkWell(
                key: items[i].key,
                borderRadius: BorderRadius.circular(14),
                onTap: items[i].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 5,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      KitIcon(items[i].icon, size: 26),
                      const SizedBox(height: 7),
                      Text(
                        items[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Kit.textOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class KitMetric {
  const KitMetric(this.title, this.value, this.unit, {this.onTap, this.key});
  final String title;
  final String value;
  final String unit;
  final VoidCallback? onTap;
  final Key? key;
}

/// `.metrics`: 2-col grid; cards tinted green/amber/rose/blue in order.
class KitMetrics extends StatelessWidget {
  const KitMetrics(this.items, {super.key});
  final List<KitMetric> items;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = i; j < i + 2; j++) ...[
                if (j > i) const SizedBox(width: 10),
                Expanded(
                  child: j < items.length
                      ? _metric(context, items[j], j, dark)
                      : const SizedBox(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _metric(BuildContext context, KitMetric m, int i, bool dark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      constraints: const BoxConstraints(minHeight: 105),
      decoration: BoxDecoration(
        color: dark ? Kit.dInput : Kit.metricColors[i % 4],
        borderRadius: BorderRadius.circular(18),
        border: dark ? Border.all(color: Kit.dInputBorder) : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: m.key,
          borderRadius: BorderRadius.circular(18),
          onTap: m.onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.title,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: Kit.textOf(context),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      m.value,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Kit.textOf(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  m.unit,
                  style: TextStyle(fontSize: 11, color: Kit.mutedOf(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.record`: title (b) + subtitle (small) · status (strong) · chevron.
class KitRecord extends StatelessWidget {
  const KitRecord({
    super.key,
    required this.title,
    this.subtitle,
    this.status,
    this.statusColor,
    this.leadingIcon,
    this.onTap,
    this.showChevron = true,
    this.divider = true,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final String? status;
  final Color? statusColor;
  final String? leadingIcon;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool divider;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: divider
            ? Border(bottom: BorderSide(color: dark ? Kit.dBorder : Kit.line))
            : null,
      ),
      child: Row(
        children: [
          if (leadingIcon != null) ...[
            KitIcon(leadingIcon!, size: 22),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Kit.textOf(context),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 11, color: Kit.mutedOf(context)),
                  ),
              ],
            ),
          ),
          if (status != null) ...[
            const SizedBox(width: 9),
            Text(
              status!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: statusColor ?? Kit.greenOf(context),
              ),
            ),
          ],
          ?trailing,
          if (showChevron) ...[
            const SizedBox(width: 8),
            KitIcon('chevron', size: 16),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}

/// `.kv`: small muted label · value (12sp), space-between.
class KitKV extends StatelessWidget {
  const KitKV(this.label, this.value, {super.key, this.valueLtr = false});
  final String label;
  final String value;
  final bool valueLtr;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Kit.mutedOf(context)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            textDirection: valueLtr ? TextDirection.ltr : null,
            style: TextStyle(fontSize: 12, color: Kit.textOf(context)),
          ),
        ),
      ],
    ),
  );
}

class KitChip {
  const KitChip(this.label, {this.onTap, this.selected = false, this.key});
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final Key? key;
}

/// `.chips`: rounded chips; selected (or first) is lime.
class KitChips extends StatelessWidget {
  const KitChips(this.chips, {super.key, this.firstSelected = true});
  final List<KitChip> chips;
  final bool firstSelected;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final anySel = chips.any((c) => c.selected);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 7),
              () {
                final sel = anySel
                    ? chips[i].selected
                    : (firstSelected && i == 0);
                final bg = sel ? Kit.lime : (dark ? Kit.dInput : Kit.chipBg);
                return Material(
                  color: bg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: sel
                          ? Kit.lime
                          : (dark ? Kit.dInputBorder : Kit.chipBorder),
                    ),
                  ),
                  child: InkWell(
                    key: chips[i].key,
                    borderRadius: BorderRadius.circular(12),
                    onTap: chips[i].onTap,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 36),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        child: Text(
                          chips[i].label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                            color: sel
                                ? Kit.greenDeep
                                : (dark ? Kit.dText : Kit.chipText),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.btn` (secondary) / `.btn.primary`.
class KitButton extends StatelessWidget {
  const KitButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.primary = false,
    this.danger = false,
    this.margin = const EdgeInsets.symmetric(vertical: 10),
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool primary;
  final bool danger;
  final EdgeInsets margin;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final fg = primary
        ? Colors.white
        : danger
        ? const Color(0xFFB74242)
        : (dark ? Kit.dText : Kit.green);
    final bg = primary
        ? (danger ? const Color(0xFFB74242) : Kit.green)
        : (dark ? Kit.dInput : Colors.white);
    final enabled = onPressed != null && !busy;
    // v3: disabled secondary buttons turn muted; primary keeps colour
    // at reduced opacity so the state stays perceivable.
    final fgEff = !enabled && !primary ? Kit.mutedOf(context) : fg;
    return Padding(
      padding: margin,
      child: Opacity(
        opacity: enabled || !primary ? 1 : 0.6,
        child: Container(
          decoration: const BoxDecoration(),
          child: Material(
            color: bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: primary ? bg : (dark ? Kit.dInputBorder : Kit.border),
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: enabled ? onPressed : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (busy)
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: fgEff,
                          ),
                        )
                      else if (icon != null)
                        KitIcon(
                          icon!,
                          size: 22,
                          color: primary ? Colors.white : null,
                        ),
                      if (busy || icon != null) const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: fgEff,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.pair`: two equal columns with a 10dp gap.
class KitPair extends StatelessWidget {
  const KitPair(this.a, this.b, {super.key});
  final Widget a;
  final Widget b;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 10),
      Expanded(child: b),
    ],
  );
}

InputDecoration kitInputDecoration(
  BuildContext context, {
  String? hint,
  Widget? suffix,
  Widget? prefix,
  String? error,
}) {
  final dark = Kit.dark(context);
  OutlineInputBorder b(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(13),
    borderSide: BorderSide(color: c),
  );
  return InputDecoration(
    hintText: hint,
    errorText: error,
    suffixIcon: suffix,
    prefixIcon: prefix,
    filled: true,
    isDense: true,
    fillColor: dark ? Kit.dInput : Kit.inputFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    border: b(dark ? Kit.dInputBorder : Kit.inputBorder),
    enabledBorder: b(dark ? Kit.dInputBorder : Kit.inputBorder),
    focusedBorder: b(Kit.green),
    hintStyle: TextStyle(color: Kit.mutedOf(context), fontSize: 14),
  );
}

/// `label` (bold 12sp) wrapping an `input` (48dp, radius 15).
class KitField extends StatelessWidget {
  const KitField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.keyboardType,
    this.obscure = false,
    this.onChanged,
    this.validator,
    this.suffix,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.ltr = false,
    this.initialValue,
    this.fieldKey,
    this.error,
  });
  final String label;
  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final bool obscure;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final Widget? suffix;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;
  final bool ltr;
  final String? initialValue;
  final Key? fieldKey;
  final String? error;

  @override
  Widget build(BuildContext context) => KitLabel(
    label,
    child: TextFormField(
      key: fieldKey,
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      keyboardType: keyboardType,
      obscureText: obscure,
      onChanged: onChanged,
      validator: validator,
      readOnly: readOnly,
      onTap: onTap,
      maxLines: obscure ? 1 : maxLines,
      textDirection: ltr ? TextDirection.ltr : null,
      style: TextStyle(fontSize: 14, color: Kit.textOf(context)),
      decoration: kitInputDecoration(
        context,
        hint: hint ?? label,
        suffix: suffix,
        error: error,
      ),
    ),
  );
}

/// `label` + `select`.
class KitSelect<T> extends StatelessWidget {
  const KitSelect({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.fieldKey,
  });
  final String label;
  final T? value;
  final List<(T, String)> items;
  final ValueChanged<T?>? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) => KitLabel(
    label,
    child: DropdownButtonFormField<T>(
      key: fieldKey,
      initialValue: value,
      isExpanded: true,
      borderRadius: BorderRadius.circular(13),
      items: [
        for (final (v, l) in items)
          DropdownMenuItem<T>(value: v, child: Text(l)),
      ],
      onChanged: onChanged,
      decoration: kitInputDecoration(context),
    ),
  );
}

/// Bold 12sp label above a control (10dp vertical margin, 5dp gap).
class KitLabel extends StatelessWidget {
  const KitLabel(this.label, {super.key, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Kit.textOf(context),
          ),
        ),
        const SizedBox(height: 5),
        child,
      ],
    ),
  );
}

/// `input.search`: white pill, radius 32, soft shadow, search icon.
class KitSearch extends StatelessWidget {
  const KitSearch({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onTap,
    this.readOnly = false,
    this.fieldKey,
    this.large = false,
  });
  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool readOnly;
  final Key? fieldKey;

  /// Dashboard variant: 48dp tall, bold green hint.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final fill = dark ? Kit.dInput : Kit.searchFill;
    if (large && readOnly) {
      // `.btn.search`: a tappable bar that opens the search screen.
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Material(
          color: fill,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: fieldKey,
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const KitIcon('search', size: 22),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Kit.mutedOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final pill = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        key: fieldKey,
        controller: controller,
        onChanged: onChanged,
        onTap: onTap,
        readOnly: readOnly,
        style: TextStyle(fontSize: 14, color: Kit.textOf(context)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 12, color: Kit.mutedOf(context)),
          filled: true,
          fillColor: fill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 15,
          ),
          border: pill,
          enabledBorder: pill,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Kit.green),
          ),
        ),
      ),
    );
  }
}

/// `.notice` / `p.notice`.
class KitNotice extends StatelessWidget {
  const KitNotice(this.text, {super.key, this.warning = false, this.icon});
  final String text;
  final bool warning;
  final String? icon;
  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final fg = warning
        ? const Color(0xFF9A681E)
        : (dark ? Kit.dNoticeText : Kit.greenDeep);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: warning
            ? const Color(0xFFFFF3EB)
            : (dark ? Kit.dNotice : Kit.notice),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            KitIcon(icon!, size: 18, color: fg),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, height: 1.65, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.brand`: 76dp mark, "Helium" 32sp, small subtitle.
class KitBrand extends StatelessWidget {
  const KitBrand({super.key, this.subtitle});
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 28),
    child: Column(
      children: [
        const KitImage(
          'helium-mark',
          width: 66,
          height: 66,
          fit: BoxFit.contain,
        ),
        Text(
          'Helium',
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 30,
            letterSpacing: -1,
            fontWeight: FontWeight.w700,
            color: Kit.dark(context) ? Kit.dText : Kit.greenDeep,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle ??
              (Directionality.of(context) == TextDirection.rtl
                  ? 'حسابداری و انبارداری آفلاین'
                  : 'Offline accounting & inventory'),
          style: TextStyle(fontSize: 11, color: Kit.mutedOf(context)),
        ),
      ],
    ),
  );
}

/// `.progress` (value 0..1).
class KitProgress extends StatelessWidget {
  const KitProgress(this.value, {super.key});
  final double value;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: SizedBox(
      height: 5,
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        backgroundColor: const Color(0xFFEDF1ED),
        color: Kit.green,
      ),
    ),
  );
}

/// `h2.big` (23sp, margin 20/8).
class KitBigTitle extends StatelessWidget {
  const KitBigTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        color: Kit.textOf(context),
      ),
    ),
  );
}

/// `p`: muted paragraph, 15dp bottom margin.
class KitParagraph extends StatelessWidget {
  const KitParagraph(this.text, {super.key, this.center = false});
  final String text;
  final bool center;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      text,
      textAlign: center ? TextAlign.center : null,
      style: TextStyle(fontSize: 14, height: 1.65, color: Kit.mutedOf(context)),
    ),
  );
}

/// `small`: 11sp muted block text.
class KitSmall extends StatelessWidget {
  const KitSmall(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(fontSize: 11, color: Kit.mutedOf(context)));
}

/// `.item`: block with bottom hairline (12dp vertical padding).
class KitItem extends StatelessWidget {
  const KitItem({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final w = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Kit.dark(context) ? Kit.dBorder : Kit.itemLine,
          ),
        ),
      ),
      child: child,
    );
    return onTap == null ? w : InkWell(onTap: onTap, child: w);
  }
}

/// `.scanner` container (dark, radius 24, 290dp) with `.scanframe`.
/// Put the live camera preview in [camera]; the frame overlays it.
class KitScannerFrame extends StatelessWidget {
  const KitScannerFrame({super.key, this.camera, this.label});
  final Widget? camera;
  final String? label;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      height: 290,
      color: const Color(0xFF152820),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ?camera,
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.75,
              heightFactor: 0.44,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFB7E985), width: 3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        height: 2,
                        color: const Color(0xFFB7E985),
                      ),
                    ),
                    if (label != null)
                      Center(
                        child: Text(
                          label!,
                          style: const TextStyle(
                            color: Color(0xFFC5E3CE),
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// `.paper`: white invoice sheet (radius 4, grey hairline).
class KitPaper extends StatelessWidget {
  const KitPaper({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: const Color(0xFFD3DED5)),
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Kit.text),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class KitNavItem {
  const KitNavItem(this.label, this.icon, {this.key});
  final String label;
  final String icon;
  final Key? key;
}

/// `.nav`: white bar with a hairline top border; the active item sits
/// in a lime pill, inactive icons are greyed (grayscale, 65% opacity).
class KitBottomNav extends StatelessWidget {
  const KitBottomNav({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
  });
  final List<KitNavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  static const _grey = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 0.65, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return Container(
      decoration: BoxDecoration(
        color: dark ? Kit.dSurface : Colors.white,
        border: Border(
          top: BorderSide(color: dark ? Kit.dBorder : Kit.navBorder),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    child: InkWell(
                      key: items[i].key,
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onTap(i),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: i == index
                            ? BoxDecoration(
                                color: Kit.lime,
                                borderRadius: BorderRadius.circular(14),
                              )
                            : null,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (i == index)
                              KitIcon(items[i].icon, size: 22)
                            else
                              ColorFiltered(
                                colorFilter: _grey,
                                child: KitIcon(items[i].icon, size: 22),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              items[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: i == index
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: i == index
                                    ? Kit.greenDeep
                                    : Kit.mutedOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// `.finance-card`: dark-green gradient hero with a large amount, two
/// key/value figures and a link (dashboard).
class KitFinanceCard extends StatelessWidget {
  const KitFinanceCard({
    super.key,
    required this.label,
    required this.amount,
    required this.unit,
    required this.leftLabel,
    required this.leftValue,
    required this.rightLabel,
    required this.rightValue,
    this.linkLabel,
    this.onLink,
    this.linkKey,
  });
  final String label;
  final String amount;
  final String unit;
  final String leftLabel;
  final String leftValue;
  final String rightLabel;
  final String rightValue;
  final String? linkLabel;
  final VoidCallback? onLink;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    const sub = Color(0xFFDAEFE0);
    Widget fig(String l, String v) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l, style: const TextStyle(fontSize: 11, color: sub)),
        Text(
          v,
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 18),
      constraints: const BoxConstraints(minHeight: 180),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: const Alignment(-1, -0.6),
          end: const Alignment(1, 0.6),
          colors: dark
              ? const [Color(0xFF075639), Color(0xFF116B42)]
              : const [Color(0xFF075639), Color(0xFF128B50)],
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            end: -75,
            top: -90,
            child: Transform.rotate(
              angle: 0.5236,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  color: const Color(0x0CFFFFFF),
                  borderRadius: BorderRadius.circular(45),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: sub)),
                const SizedBox(height: 7),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      amount,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 32,
                        letterSpacing: -1,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    unit,
                    style: const TextStyle(fontSize: 11, color: sub),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0x30FFFFFF))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      fig(rightLabel, rightValue),
                      fig(leftLabel, leftValue),
                    ],
                  ),
                ),
                if (linkLabel != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: InkWell(
                      key: linkKey,
                      onTap: onLink,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          linkLabel!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFE1F8BF),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `.dashboard-lead`: greeting + page heading, with a small tag at the
/// end.
class KitDashboardLead extends StatelessWidget {
  const KitDashboardLead({
    super.key,
    required this.greeting,
    required this.title,
    this.tag,
  });
  final String greeting;
  final String title;
  final String? tag;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: TextStyle(fontSize: 12, color: Kit.mutedOf(context)),
              ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: Kit.textOf(context),
                ),
              ),
            ],
          ),
        ),
        if (tag != null)
          Text(
            tag!,
            style: TextStyle(fontSize: 12, color: Kit.mutedOf(context)),
          ),
      ],
    ),
  );
}

/// Big amount (28sp, LTR, green) for summaries.
class KitAmount extends StatelessWidget {
  const KitAmount(this.text, {super.key, this.size = 28});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      textDirection: TextDirection.ltr,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: Kit.greenOf(context),
      ),
    ),
  );
}

/// `.bars`: 7 vertical gradient bars (values 0..1) with start/end
/// captions underneath.
class KitBars extends StatelessWidget {
  const KitBars({
    super.key,
    required this.values,
    required this.startLabel,
    required this.endLabel,
  });
  final List<double> values;
  final String startLabel;
  final String endLabel;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 124,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < values.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: FractionallySizedBox(
                      heightFactor: values[i].clamp(0.02, 1),
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        decoration: const BoxDecoration(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(8),
                            bottom: Radius.circular(3),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFF16874A), Color(0xFFB7EBC8)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [KitSmall(startLabel), KitSmall(endLabel)],
        ),
      ),
    ],
  );
}

/// `.welcome-art`: the Finance hero illustration (max 300dp wide,
/// centred, 12/20 vertical margin).
class KitWelcomeArt extends StatelessWidget {
  const KitWelcomeArt({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 20),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: AspectRatio(
          aspectRatio: 320 / 220,
          child: SvgPicture.asset(
            'assets/icons/finance-hero.svg',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      ),
    ),
  );
}
