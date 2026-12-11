import 'package:flutter/material.dart';

import 'kit_assets.dart';

/// Flutter mirror of the Green v2 kit's CSS primitives (style.css).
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
  static const bg = Color(0xFFF3F6F5);
  static const surface = Colors.white;
  static const text = Color(0xFF18332A);
  static const muted = Color(0xFF536E60);
  static const small = Color(0xFF647778);
  static const green = Color(0xFF0B7A3E);
  static const greenDeep = Color(0xFF0B6739);
  static const mint = Color(0xFFE3F2E7);
  static const notice = Color(0xFFE8F5EB);
  static const chipFirst = Color(0xFFE2F4E7);
  static const border = Color(0xFFDCE7DF);
  static const line = Color(0xFFEDF1F0);
  static const itemLine = Color(0xFFE2E9E7);
  static const inputFill = Color(0xFFFBFDFB);
  static const navActive = Color(0xFFE3F3E8);
  static const shadow = Color(0x10234B33);
  static const metricColors = [
    Color(0xFFEEF8F0),
    Color(0xFFFFF8ED),
    Color(0xFFFFF1F0),
    Color(0xFFEFF8FC),
  ];
  // dark
  static const dBg = Color(0xFF15231D);
  static const dSurface = Color(0xFF23362B);
  static const dHeader = Color(0xFF22362A);
  static const dBorder = Color(0xFF33483B);
  static const dInput = Color(0xFF25392D);
  static const dInputBorder = Color(0xFF3C5544);
  static const dText = Color(0xFFE8F2EB);
  static const dMuted = Color(0xFFA7BCB9);
  static const dHero = Color(0xFF284A35);
  static const dNotice = Color(0xFF19433E);
  static const dNoticeText = Color(0xFFD0F0E7);

  static bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
  static Color surfaceOf(BuildContext c) => dark(c) ? dSurface : surface;
  static Color textOf(BuildContext c) => dark(c) ? dText : text;
  static Color mutedOf(BuildContext c) => dark(c) ? dMuted : small;
  static Color greenOf(BuildContext c) =>
      dark(c) ? const Color(0xFF5FE0BD) : greenDeep;

  static const softShadow = [
    BoxShadow(color: shadow, blurRadius: 18, offset: Offset(0, 4)),
  ];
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
  });

  final String title;
  final VoidCallback? onBack;
  final bool showBack;
  final bool showLogo;
  final bool backFirst;
  final Widget? trailing;

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final logo = SizedBox(
      width: 42,
      height: 42,
      child: showLogo
          ? const Center(child: KitImage('helium-mark', width: 32, height: 32))
          : null,
    );
    final back = SizedBox(
      width: 42,
      height: 42,
      child: showBack
          ? Material(
              color: dark ? Kit.dBorder : Colors.white,
              shape: const CircleBorder(),
              elevation: 0,
              child: InkWell(
                key: const Key('header.back'),
                customBorder: const CircleBorder(),
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
                child: Center(
                  child: Semantics(
                    label: Directionality.of(context) == TextDirection.rtl
                        ? 'بازگشت'
                        : 'Back',
                    button: true,
                    child: KitIcon(
                      'back',
                      size: 21,
                      color: dark ? Kit.dText : Kit.text,
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
    final titleW = Expanded(
      child: Text(
        title,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: dark ? Kit.dText : Kit.greenDeep,
        ),
      ),
    );
    return Material(
      color: dark ? Kit.dHeader : Kit.bg,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: backFirst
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
  });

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
            ),
      body: SafeArea(
        top: title == null,
        bottom: false,
        child: ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(16, 12, 16, bottomNav != null ? 24 : 32),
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
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: dark ? Kit.dBorder : Colors.white),
        boxShadow: dark ? null : Kit.softShadow,
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(23),
                onTap: onTap,
                child: content,
              ),
            ),
    );
  }
}

/// `h2` (16sp bold).
class KitH2 extends StatelessWidget {
  const KitH2(this.text, {super.key, this.size = 16});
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
    padding: const EdgeInsets.only(top: 18, bottom: 10),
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
                style: const TextStyle(fontSize: 12, color: Kit.green),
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
      margin: const EdgeInsets.only(bottom: 14),
      constraints: const BoxConstraints(minHeight: 150),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: dark ? Kit.dHero : Kit.mint,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (kicker != null)
                  Text(
                    kicker!,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: dark ? const Color(0xFFD2EAD8) : Kit.greenDeep,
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
                      color: dark ? const Color(0xFFD2EAD8) : Kit.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (image != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: KitImage(image!, fit: BoxFit.contain),
              ),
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

/// `.roundtiles`: up to 5 round white bubbles with bold labels.
class KitRoundTiles extends StatelessWidget {
  const KitRoundTiles(this.items, {super.key});
  final List<KitTileItem> items;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 22),
      child: Row(
        children: [
          for (final it in items)
            Expanded(
              child: InkWell(
                key: it.key,
                onTap: it.onTap,
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: dark ? Kit.dHeader : Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: dark ? null : Kit.softShadow,
                      ),
                      alignment: Alignment.center,
                      child: KitIcon(it.icon, size: 27, color: Kit.green),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      it.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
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

/// `.tiles`: 4-column white cards, icon over label.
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
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        shrinkWrap: true,
        childAspectRatio: 0.92,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final it in items)
            Material(
              color: dark ? Kit.dHeader : Colors.white,
              borderRadius: BorderRadius.circular(20),
              elevation: 0,
              shadowColor: Kit.shadow,
              child: InkWell(
                key: it.key,
                borderRadius: BorderRadius.circular(20),
                onTap: it.onTap,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: dark ? null : Kit.softShadow,
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 4,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      KitIcon(it.icon, size: 26, color: Kit.green),
                      const SizedBox(height: 7),
                      Text(
                        it.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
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
      margin: const EdgeInsets.only(bottom: 14),
      constraints: const BoxConstraints(minHeight: 100),
      decoration: BoxDecoration(
        color: dark ? Kit.dSurface : Kit.metricColors[i % 4],
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: dark ? Kit.dBorder : Colors.white),
        boxShadow: dark ? null : Kit.softShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: m.key,
          borderRadius: BorderRadius.circular(23),
          onTap: m.onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Kit.greenOf(context),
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
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: divider
            ? Border(bottom: BorderSide(color: dark ? Kit.dBorder : Kit.line))
            : null,
      ),
      child: Row(
        children: [
          if (leadingIcon != null) ...[
            KitIcon(leadingIcon!, size: 21, color: Kit.green),
            const SizedBox(width: 8),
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
            const SizedBox(width: 8),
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
            KitIcon('chevron', size: 14, color: Kit.mutedOf(context)),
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
        const SizedBox(width: 8),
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

/// `.chips`: pill chips; selected (or first) is mint.
class KitChips extends StatelessWidget {
  const KitChips(this.chips, {super.key, this.firstSelected = true});
  final List<KitChip> chips;
  final bool firstSelected;

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    final anySel = chips.any((c) => c.selected);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Material(
                color: (anySel ? chips[i].selected : (firstSelected && i == 0))
                    ? (dark ? Kit.dNotice : Kit.chipFirst)
                    : (dark ? Kit.dSurface : Colors.white),
                shape: StadiumBorder(
                  side: BorderSide(color: dark ? Kit.dBorder : Kit.border),
                ),
                child: InkWell(
                  key: chips[i].key,
                  customBorder: const StadiumBorder(),
                  onTap: chips[i].onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: Text(
                      chips[i].label,
                      style: TextStyle(
                        fontSize: 12,
                        color: dark ? Kit.dNoticeText : Kit.greenDeep,
                      ),
                    ),
                  ),
                ),
              ),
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
    return Padding(
      padding: margin,
      child: Opacity(
        opacity: enabled ? 1 : 0.6,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: dark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x09234B33),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
          ),
          child: Material(
            color: bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: primary ? bg : (dark ? Kit.dInputBorder : Kit.border),
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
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
                            color: fg,
                          ),
                        )
                      else if (icon != null)
                        KitIcon(icon!, size: 21, color: fg),
                      if (busy || icon != null) const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: fg,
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
    borderRadius: BorderRadius.circular(15),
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
    border: b(dark ? Kit.dInputBorder : Kit.border),
    enabledBorder: b(dark ? Kit.dInputBorder : Kit.border),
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
      borderRadius: BorderRadius.circular(15),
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
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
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
    final pill = OutlineInputBorder(
      borderRadius: BorderRadius.circular(32),
      borderSide: BorderSide(color: dark ? Kit.dBorder : Colors.white),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: dark ? null : Kit.softShadow,
      ),
      child: TextField(
        key: fieldKey,
        controller: controller,
        onChanged: onChanged,
        onTap: onTap,
        readOnly: readOnly,
        style: TextStyle(fontSize: 14, color: Kit.textOf(context)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: large
              ? const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Kit.greenDeep,
                )
              : TextStyle(fontSize: 14, color: Kit.mutedOf(context)),
          filled: true,
          fillColor: dark ? Kit.dSurface : Colors.white,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 18,
            vertical: large ? 16 : 13,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
            child: KitIcon(
              'search',
              size: 21,
              color: large ? Kit.greenDeep : Kit.mutedOf(context),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          border: pill,
          enabledBorder: pill,
          focusedBorder: pill.copyWith(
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
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warning
            ? const Color(0xFFFFF8ED)
            : (dark ? Kit.dNotice : Kit.notice),
        borderRadius: BorderRadius.circular(17),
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
    padding: const EdgeInsets.only(top: 12, bottom: 24),
    child: Column(
      children: [
        const KitImage('helium-mark', width: 76, height: 76),
        Text(
          'Helium',
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 32,
            fontWeight: FontWeight.w700,
            color: Kit.dark(context) ? Kit.dText : const Color(0xFF172B2B),
          ),
        ),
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
      height: 6,
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        backgroundColor: const Color(0xFFDBE9E5),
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
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 23,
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
    padding: const EdgeInsets.only(bottom: 15),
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
      color: const Color(0xFF162C25),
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
                  border: Border.all(color: const Color(0xFF81E6A0), width: 3),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        height: 2,
                        color: const Color(0xFF82EF9C),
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
      border: Border.all(color: const Color(0xFFCBD5CF)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x15234B33),
          blurRadius: 18,
          offset: Offset(0, 4),
        ),
      ],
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

/// `.nav`: white bar, top radius 25, active item in a mint pill.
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

  @override
  Widget build(BuildContext context) {
    final dark = Kit.dark(context);
    return Container(
      decoration: BoxDecoration(
        color: dark ? Kit.dHeader : const Color(0xFFFCFEFD),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        border: Border.all(color: dark ? Kit.dBorder : Colors.white),
        boxShadow: const [
          BoxShadow(color: Kit.shadow, blurRadius: 20, offset: Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 10, 5, 12),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    child: InkWell(
                      key: items[i].key,
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => onTap(i),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: i == index
                            ? BoxDecoration(
                                color: dark ? Kit.dNotice : Kit.navActive,
                                borderRadius: BorderRadius.circular(18),
                              )
                            : null,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            KitIcon(
                              items[i].icon,
                              size: 21,
                              color: i == index
                                  ? Kit.green
                                  : Kit.mutedOf(context),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              items[i].label,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: i == index
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: i == index
                                    ? Kit.green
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
          ),
        ),
      ),
    );
  }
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
