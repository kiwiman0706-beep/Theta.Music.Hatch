import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../screens.dart' show ArtImage;

import 'hud_theme.dart';

/// ThetaHomeHatch の部品（ui/Bits.kt・Dashboard.kt）を Flutter に移したもの

/// 四隅のかぎ括弧（⌜ ⌝ ⌞ ⌟）
class CornersPainter extends CustomPainter {
  final Color color;
  final double length, width;
  const CornersPainter(this.color, {this.length = 8, this.width = 1.5});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = width;
    final l = length, r = size.width, b = size.height;
    for (final (a, c) in [
      (const Offset(0, 0), Offset(l, 0)),
      (const Offset(0, 0), Offset(0, l)),
      (Offset(r, 0), Offset(r - l, 0)),
      (Offset(r, 0), Offset(r, l)),
      (Offset(0, b), Offset(l, b)),
      (Offset(0, b), Offset(0, b - l)),
      (Offset(r, b), Offset(r - l, b)),
      (Offset(r, b), Offset(r, b - l)),
    ]) {
      canvas.drawLine(a, c, p);
    }
  }

  @override
  bool shouldRepaint(CornersPainter old) => old.color != color;
}

/// 斜線の帯（警告テープ風）
class Stripes extends StatelessWidget {
  final Color color;
  final double height, gap;
  const Stripes({super.key, required this.color, this.height = 5, this.gap = 7});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ClipRect(child: CustomPaint(painter: _StripesPainter(color, gap), size: Size.infinite)),
      );
}

class _StripesPainter extends CustomPainter {
  final Color color;
  final double gap;
  _StripesPainter(this.color, this.gap);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = gap * 0.45;
    for (var x = -size.height; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) => old.color != color;
}

/// 目盛り：細い縦線を等間隔に（5 本ごとに長く）
class Ticks extends StatelessWidget {
  final Color? color;
  final double height;
  const Ticks({super.key, this.color, this.height = 8});

  @override
  Widget build(BuildContext context) {
    final c = color ?? HudScope.of(context).line;
    return SizedBox(height: height, child: CustomPaint(painter: _TicksPainter(c), size: Size.infinite));
  }
}

class _TicksPainter extends CustomPainter {
  final Color color;
  _TicksPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    var i = 0;
    for (var x = 0.0; x <= size.width; x += 6, i++) {
      final h = i % 5 == 0 ? size.height : size.height * 0.5;
      canvas.drawLine(Offset(x, size.height), Offset(x, size.height - h), p);
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) => old.color != color;
}

/// 背景の模様（ALERT の走査線・SCI-FI の方眼）
class BackdropPainter extends CustomPainter {
  final Palette p;
  BackdropPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (p.backdrop == 'velvet') {
      // AURUM：紺のベルベット。中ほど（上から 38%）が青く明るい放射グラデーション、毛並みの粒、四隅を暗く
      canvas.drawRect(
          rect,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(0, -0.24),
              radius: 1.05,
              colors: [Color(0xFF1F4C96), Color(0xFF0E2860), Color(0xFF071330), Color(0xFF020814)],
              stops: [0, 0.35, 0.7, 1],
            ).createShader(rect));
      final grain = Paint();
      var seed = 11;
      for (var i = 0; i < (size.width * size.height / 90).clamp(0, 20000); i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final x = (seed % 10007) / 10007 * size.width;
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final y = (seed % 10009) / 10009 * size.height;
        grain.color = (seed & 1) == 0 ? const Color(0x0DFFFFFF) : const Color(0x14000000);
        canvas.drawRect(Rect.fromLTWH(x, y, 1, 1.6), grain);
      }
      canvas.drawRect(
          rect,
          Paint()
            ..shader = const RadialGradient(
              radius: 0.95,
              colors: [Color(0x00000000), Color(0x00000000), Color(0x8C000000)],
              stops: [0, 0.6, 1],
            ).createShader(rect));
      return;
    }
    if (p.backdrop == 'dusk') {
      // DUSK：左上→右下の夕暮れのグラデーションに、白 4% の 40dp 方眼
      canvas.drawRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFD8957F), Color(0xFF9C8078), Color(0xFF4E6766), Color(0xFF263D3F)],
            ).createShader(rect));
      final paint = Paint()
        ..color = const Color(0x0AFFFFFF)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += 40) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
      for (var y = 0.0; y < size.height; y += 40) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
      return;
    }
    if (p.backdrop == 'dots') {
      // NOTE：18dp ごとに半径 1.3dp の点、fg の 13%
      final paint = Paint()..color = p.fg.withValues(alpha: 0.13);
      for (var x = 9.0; x < size.width; x += 18) {
        for (var y = 9.0; y < size.height; y += 18) {
          canvas.drawCircle(Offset(x, y), 1.3, paint);
        }
      }
      return;
    }
    if (p.backdrop == 'scan') {
      final paint = Paint()
        ..color = p.accent.withValues(alpha: 0.05)
        ..strokeWidth = 1;
      for (var y = 0.0; y < size.height; y += 4) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    } else if (p.backdrop == 'grid' || p.backdrop == 'lines') {
      // grid：widget の 7%・28dp、lines（WINDOW）：白の 22%・36dp
      final lines = p.backdrop == 'lines';
      final step = lines ? 36.0 : 28.0;
      final paint = Paint()
        ..color = lines ? const Color(0x38FFFFFF) : p.widget.withValues(alpha: 0.07)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
      for (var y = 0.0; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    } else if (p.backdrop == 'pixel') {
      // LCD：fg の 3.5%、3dp ごとの横線
      final paint = Paint()
        ..color = p.fg.withValues(alpha: 0.035)
        ..strokeWidth = 1;
      for (var y = 0.0; y < size.height; y += 3) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    } else if (p.backdrop == 'rain') {
      // TERMINAL：18dp ごとの列に accent の点（流れる文字の列の代わりに、決まった並びの点）
      final paint = Paint();
      var seed = 7;
      for (var x = 9.0; x < size.width; x += 18) {
        for (var y = 0.0; y < size.height; y += 14) {
          seed = (seed * 1103515245 + 12345) & 0x7fffffff;
          final a = (seed % 100) / 1000.0; // 0〜10%
          if (a < 0.03) continue;
          paint.color = p.accent.withValues(alpha: a);
          canvas.drawRect(Rect.fromLTWH(x, y, 2, 6), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(BackdropPainter old) => old.p != p;
}

/// 見出し：オレンジの小さな四角＋等幅の文字（「■ SYS.TIME」）
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    return Row(children: [
      Container(width: 6, height: 6, color: p.accent),
      const SizedBox(width: 8),
      Text(text, style: TextStyle(color: p.faint, fontSize: 11, letterSpacing: 2, fontFamily: p.mono)),
    ]);
  }
}

/// 計器の区画：見出し（[ CODE ] 日本語 ////）と四隅のかぎ括弧。POP は角丸の枠に色の帯。
class HudPanel extends StatelessWidget {
  final String code;
  final String title;
  final Widget child;
  final bool expand; // 子を残りの高さいっぱいに（リスト用）
  final Widget? trailing;
  final EdgeInsets padding;
  const HudPanel({
    super.key,
    required this.code,
    required this.title,
    required this.child,
    this.expand = false,
    this.trailing,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    final body = expand ? Expanded(child: child) : child;
    if (p.pop) {
      final band = switch (code.hashCode % 3) { 0 => p.accent, 1 => p.accent3, _ => p.accent2 };
      final onBand = band == p.accent ? p.onAccent : p.fg;
      return PopShadow(
        radius: p.radius,
        child: Container(
          decoration: BoxDecoration(
            color: p.panel,
            borderRadius: BorderRadius.circular(p.radius),
            border: Border.all(color: p.line, width: p.lineWidth),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [
            Container(
              color: band,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                Text(code, style: TextStyle(color: onBand, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: TextStyle(color: onBand, fontSize: 12))),
                ?trailing,
              ]),
            ),
            Container(height: p.lineWidth, color: p.line),
            if (expand) Expanded(child: Padding(padding: padding, child: child)) else Padding(padding: padding, child: child),
          ]),
        ),
      );
    }
    return CustomPaint(
      // 角丸のスキン（TERMINAL・LCD）にはかぎ括弧を付けない
      foregroundPainter: p.rounded || p.agency ? null : CornersPainter(p.accent),
      child: AgencyFrame(
        child: Container(
        decoration: p.agency
            ? null
            : BoxDecoration(
                border: Border.all(color: p.line, width: p.lineWidth),
                borderRadius: p.rounded ? BorderRadius.circular(p.radius) : null,
              ),
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Row(children: [
              Text('[ $code ]', style: TextStyle(color: p.accent, fontSize: 11, letterSpacing: 2, fontFamily: p.mono)),
              const SizedBox(width: 8),
              Text(title, style: TextStyle(color: p.muted, fontSize: 11)),
              const SizedBox(width: 8),
              Expanded(child: Stripes(color: p.line)),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ]),
            const SizedBox(height: 8),
            body,
          ],
        ),
      ),
      ),
    );
  }
}

/// AURUM（影 agency）の台：角を切った紺の台に、金のグラデーションの縁と内側の細い金の線、外へ青い光。
/// それ以外のスキンでは何もしない（child をそのまま返す）
class AgencyFrame extends StatelessWidget {
  final Widget child;
  final bool focused;
  final double cut;
  const AgencyFrame({super.key, required this.child, this.focused = false, this.cut = 12});

  static Path path(Size s, double cut) => Path()
    ..moveTo(cut, 0)
    ..lineTo(s.width - cut, 0)
    ..lineTo(s.width, cut)
    ..lineTo(s.width, s.height - cut)
    ..lineTo(s.width - cut, s.height)
    ..lineTo(cut, s.height)
    ..lineTo(0, s.height - cut)
    ..lineTo(0, cut)
    ..close();

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    if (!p.agency) return child;
    return CustomPaint(
      painter: _AgencyBack(p, cut, focused),
      foregroundPainter: _AgencyEdge(p, cut, focused),
      child: ClipPath(clipper: _CutClipper(cut), child: child),
    );
  }
}

class _CutClipper extends CustomClipper<Path> {
  final double cut;
  _CutClipper(this.cut);
  @override
  Path getClip(Size size) => AgencyFrame.path(size, cut);
  @override
  bool shouldReclip(_CutClipper old) => old.cut != cut;
}

class _AgencyBack extends CustomPainter {
  final Palette p;
  final double cut;
  final bool focused;
  _AgencyBack(this.p, this.cut, this.focused);

  @override
  void paint(Canvas canvas, Size size) {
    final path = AgencyFrame.path(size, cut);
    // 外へ広がる青い光
    canvas.drawPath(
        path,
        Paint()
          ..color = p.widget.withValues(alpha: focused ? 0.55 : 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, focused ? 16 : 11));
    // 紺の台（上が少し明るい）
    canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(p.card, p.raised, 0.6)!, p.card],
          ).createShader(Offset.zero & size));
  }

  @override
  bool shouldRepaint(_AgencyBack old) => old.p != p || old.focused != focused;
}

class _AgencyEdge extends CustomPainter {
  final Palette p;
  final double cut;
  final bool focused;
  _AgencyEdge(this.p, this.cut, this.focused);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // 金のグラデーションの縁（明るい金 → 暗い金 → 明るい金）
    canvas.drawPath(
        AgencyFrame.path(size, cut),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = focused ? 2.4 : 1.6
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [const Color(0xFFF3DC95), p.accent, p.accent3, p.accent, const Color(0xFFF3DC95)],
            stops: const [0, 0.25, 0.5, 0.75, 1],
          ).createShader(rect));
    // 内側の細い金の線
    const inset = 4.0;
    final inner = AgencyFrame.path(Size(size.width - inset * 2, size.height - inset * 2), cut - inset * 0.6)
        .shift(const Offset(inset, inset));
    canvas.drawPath(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = p.accent.withValues(alpha: 0.45));
  }

  @override
  bool shouldRepaint(_AgencyEdge old) => old.p != p || old.focused != focused;
}

/// POP のボタンの右下にずらした影
class PopShadow extends StatelessWidget {
  final Widget child;
  final double radius;
  const PopShadow({super.key, required this.child, this.radius = 8});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    // hard：右下 3dp の fg 色の影（POP・WINDOW）、soft：ぼかした浮き出し（BRAUN・SOFT）
    if (p.shadow == 'none') return child;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: p.shadow == 'hard'
            ? [BoxShadow(color: p.fg, offset: const Offset(3, 3))]
            : [
                BoxShadow(color: Colors.black.withValues(alpha: 0.14), offset: const Offset(3, 4), blurRadius: 10),
                const BoxShadow(color: Color(0x99FFFFFF), offset: Offset(-2, -2), blurRadius: 6),
              ],
      ),
      child: child,
    );
  }
}

/// 角を 1 つ落とした矩形のボタン。primary はアクセント色で塗る
class PillButton extends StatelessWidget {
  final String? text;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;
  final double minHeight;
  final double iconSize;
  const PillButton({
    super.key,
    this.text,
    this.icon,
    this.onTap,
    this.primary = false,
    this.minHeight = 40,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    final enabled = onTap != null;
    final fg = !enabled ? p.faint : (primary ? p.onAccent : p.fg);
    final bg = primary ? p.accent : (p.pop ? p.panel : Colors.transparent);
    return PopShadow(
      child: Material(
        color: bg,
        shape: p.shape(side: primary && !p.pop ? p.accent : p.line),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) Icon(icon, color: fg, size: iconSize),
                if (icon != null && text != null) const SizedBox(width: 6),
                if (text != null)
                  Text(text!, style: TextStyle(color: fg, fontSize: 13, letterSpacing: 0.5, fontFamily: p.mono)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// 種類などを示す小さな札（DIR・FLAC など）。highlight で塗る
class HudBadge extends StatelessWidget {
  final String text;
  final bool highlight;
  final VoidCallback? onTap;
  final double width;
  const HudBadge(this.text, {super.key, this.highlight = false, this.onTap, this.width = 46});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: highlight ? p.accent : Colors.transparent,
          border: Border.all(color: highlight ? p.accent : p.line),
          borderRadius: BorderRadius.circular(p.pop ? 6 : 0),
        ),
        child: Text(text,
            maxLines: 1,
            style: TextStyle(color: highlight ? p.onAccent : p.muted, fontSize: 11, fontFamily: p.mono)),
      ),
    );
  }
}

/// 計器の読み（NET / OFFLINE のような箱）。左に太い線
class ReadoutBox extends StatelessWidget {
  final String label;
  final String value;
  final bool accent;
  const ReadoutBox(this.label, this.value, {super.key, this.accent = false});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    final c = accent ? p.accent : p.faint;
    return Container(
      decoration: BoxDecoration(
        color: p.pop ? p.panel : null,
        border: Border.all(color: accent ? p.accent : p.line, width: p.lineWidth),
        borderRadius: BorderRadius.circular(p.pop ? 8 : 0),
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 3, color: c),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label,
                    maxLines: 1,
                    style: TextStyle(color: p.faint, fontSize: 10, letterSpacing: 1.5, fontFamily: p.mono)),
                const SizedBox(height: 4),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: accent ? p.accent : p.fg, fontSize: 14, fontFamily: p.mono)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 押せる行。zebra に並び順を渡すと奇数行に薄い地を敷く
class HudRow extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress; // お気に入りの登録など
  final int zebra;
  final bool active;
  const HudRow({super.key, required this.child, this.onTap, this.onLongPress, this.zebra = -1, this.active = false});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    return Material(
      color: active ? p.accent.withValues(alpha: 0.18) : (zebra % 2 == 1 ? p.zebra : Colors.transparent),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: child),
        ),
      ),
    );
  }
}

/// 2 行（タイトルと補足）
class TwoLines extends StatelessWidget {
  final String title;
  final String? sub;
  final bool bold;
  final Color? color;
  const TwoLines(this.title, this.sub, {super.key, this.bold = false, this.color});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: color ?? p.fg, fontSize: 15, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
      if (sub != null && sub!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12)),
        ),
    ]);
  }
}

/// 頭文字の箱（かぎ括弧付き）
class Initial extends StatelessWidget {
  final String text;
  final double size;
  const Initial(this.text, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    final ch = text.isEmpty ? '?' : text.characters.first.toUpperCase();
    return CustomPaint(
      foregroundPainter: CornersPainter(p.accent, length: 6),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.raised, border: Border.all(color: p.line)),
        child: Text(ch, style: TextStyle(color: p.fg, fontSize: size * 0.38)),
      ),
    );
  }
}

class Note extends StatelessWidget {
  final String text;
  const Note(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Text(text, style: TextStyle(color: p.faint, fontSize: 12, height: 1.6)),
    );
  }
}

/// 細い線の進捗バー（目盛り付き）
class HudProgress extends StatelessWidget {
  final double value;
  const HudProgress(this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 6,
        child: Stack(children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: p.line, width: p.lineWidth),
                borderRadius: BorderRadius.circular(p.pop ? 3 : 0),
              ),
            ),
          ),
          FractionallySizedBox(
            widthFactor: v,
            child: Container(
              decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(p.pop ? 3 : 0)),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 3),
      const Ticks(height: 5),
    ]);
  }
}

/// 画面の下に短いお知らせ（HUD の配色）
void hudToast(BuildContext context, String message) {
  final p = HudScope.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(milliseconds: 1600),
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.raised,
      shape: p.pop
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: p.line, width: 1.5))
          : BeveledRectangleBorder(
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(8)), side: BorderSide(color: p.accent)),
      content: Text(message, style: TextStyle(color: p.fg, fontFamily: p.mono, fontSize: 13)),
    ));
}

/// ★ の印（お気に入り）
class FavStar extends StatelessWidget {
  final bool on;
  final double size;
  const FavStar(this.on, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    return Icon(on ? Icons.star : Icons.star_border, size: size, color: on ? p.accent : p.faint);
  }
}

/// かぎ括弧付きのアルバムアート
class HudArt extends StatelessWidget {
  final ArtRef? art;
  final double? size;
  const HudArt(this.art, {super.key, this.size});

  @override
  Widget build(BuildContext context) {
    final p = HudScope.of(context);
    final ph = Container(
      color: p.raised,
      alignment: Alignment.center,
      child: LayoutBuilder(
        builder: (context, c) => Icon(Icons.album_outlined, color: p.faint, size: (c.maxWidth * 0.4).clamp(14, 64)),
      ),
    );
    Widget img = ArtImage(art, key: ValueKey(art?.key), placeholder: ph);
    img = Container(
      decoration: BoxDecoration(
        border: Border.all(color: p.line, width: p.lineWidth),
        borderRadius: BorderRadius.circular(p.pop ? 8 : 0),
      ),
      clipBehavior: p.pop ? Clip.antiAlias : Clip.none,
      child: img,
    );
    if (!p.pop) {
      img = CustomPaint(foregroundPainter: CornersPainter(p.accent, length: size != null && size! < 60 ? 5 : 9), child: img);
    }
    if (size != null) return SizedBox(width: size, height: size, child: img);
    return AspectRatio(aspectRatio: 1, child: img);
  }
}
