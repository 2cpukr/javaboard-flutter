import 'package:flutter/material.dart';

/// SNS 상표 하나: 동그라미 색(흰색이면 테두리도), 그림의 크기, 색마다의 모양.
class _Brand {
  const _Brand(
    this.background,
    this.size,
    this.view,
    this.shapes, {
    this.border,
  });

  final Color background;
  final Color? border;

  /// 동그라미 안에 그릴 크기.
  final double size;

  /// [shapes]가 그려진 네모의 한 변.
  final double view;

  /// 색과 SVG 경로. 절대 자리의 M·L·C·Z만 씁니다([_path]).
  final List<(Color, String)> shapes;
}

/// 모양과 색은 각 회사가 정한 그대로 씁니다(네이버·카카오·애플 모양은 Simple Icons, CC0).
const _brands = {
  'naver': _Brand(Color(0xFF03C75A), 17, 24, [
    (
      Colors.white,
      'M16.27 12.85L7.38 0L0 0L0 24L7.73 24L7.73 11.16L16.62 24L24 24L24 0'
          'L16.27 0Z',
    ),
  ]),
  'kakao': _Brand(Color(0xFFFEE500), 27, 24, [
    (
      Color(0xFF191919),
      'M12 18.75C11.41 18.75 10.83 18.71 10.27 18.63C9.71 19.03 6.46 21.31 '
          '6.15 21.35C6.15 21.35 6.02 21.4 5.92 21.34C5.81 21.27 5.83 21.11 '
          '5.83 21.11C5.86 20.89 6.67 18.09 6.82 17.58C4.07 16.22 2.25 13.81 '
          '2.25 11.06C2.25 6.82 6.62 3.38 12 3.38C17.38 3.38 21.75 6.82 21.75 '
          '11.06C21.75 15.31 17.38 18.75 12 18.75Z',
    ),
  ]),
  'google': _Brand(Colors.white, 21, 48, border: Color(0xFFC4C7C5), [
    (
      Color(0xFFEA4335),
      'M24 9.5C27.54 9.5 30.71 10.72 33.21 13.1L40.06 6.25C35.9 2.38 30.47 0 '
          '24 0C14.62 0 6.51 5.38 2.56 13.22L10.54 19.41C12.43 13.72 17.74 9.5 '
          '24 9.5Z',
    ),
    (
      Color(0xFF4285F4),
      'M46.98 24.55C46.98 22.98 46.83 21.46 46.6 20L24 20L24 29.02L36.94 '
          '29.02C36.36 31.98 34.68 34.5 32.16 36.2L39.89 42.2C44.4 38.02 46.98 '
          '31.84 46.98 24.55Z',
    ),
    (
      Color(0xFFFBBC05),
      'M10.53 28.59C10.05 27.14 9.77 25.6 9.77 24C9.77 22.4 10.04 20.86 10.53 '
          '19.41L2.55 13.22C0.92 16.46 0 20.12 0 24C0 27.88 0.92 31.54 2.56 '
          '34.78L10.53 28.59Z',
    ),
    (
      Color(0xFF34A853),
      'M24 48C30.48 48 35.93 45.87 39.89 42.19L32.16 36.19C30.01 37.64 27.24 '
          '38.49 24 38.49C17.74 38.49 12.43 34.27 10.53 28.58L2.55 34.77C6.51 '
          '42.62 14.62 48 24 48Z',
    ),
  ]),
  'apple': _Brand(Colors.black, 22, 24, [
    (
      Colors.white,
      'M12.15 6.9C11.2 6.9 9.74 5.82 8.19 5.86C6.15 5.88 4.28 7.04 3.23 8.87'
          'C1.11 12.54 2.68 17.97 4.75 20.96C5.76 22.41 6.96 24.05 8.54 24'
          'C10.06 23.93 10.63 23.01 12.48 23.01C14.31 23.01 14.83 24 16.44 '
          '23.96C18.07 23.93 19.11 22.48 20.11 21.01C21.27 19.32 21.75 17.69 '
          '21.78 17.6C21.74 17.58 18.59 16.38 18.56 12.74C18.53 9.7 21.04 8.25 '
          '21.15 8.18C19.72 6.09 17.53 5.86 16.76 5.81C14.76 5.65 13.09 6.9 '
          '12.15 6.9ZM15.53 3.83C16.37 2.82 16.93 1.4 16.77 0C15.57 0.05 14.11 '
          '0.81 13.24 1.82C12.46 2.71 11.79 4.16 11.97 5.53C13.31 5.64 14.68 '
          '4.84 15.53 3.83Z',
    ),
  ]),
};

Path _path(String shape) {
  final path = Path();
  for (final step in RegExp('([MLCZ])([^MLCZ]*)').allMatches(shape)) {
    final n = [
      for (final at in RegExp(r'[\d.]+').allMatches(step[2]!))
        double.parse(at[0]!)
    ];
    switch (step[1]) {
      case 'M':
        path.moveTo(n[0], n[1]);
      case 'L':
        path.lineTo(n[0], n[1]);
      case 'C':
        path.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
      default:
        path.close();
    }
  }
  return path;
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.brand);

  final _Brand brand;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / brand.view);
    for (final (color, shape) in brand.shapes) {
      canvas.drawPath(_path(shape), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.brand != brand;
}

/// SNS 상표 아이콘으로 된 동그란 버튼. 보이는 글자는 없고, 화면 낭독기는 [tooltip]을 읽습니다.
/// 모르는 SNS면 이름의 첫 글자를 보입니다.
class SocialMarkButton extends StatelessWidget {
  const SocialMarkButton({
    super.key,
    required this.id,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final String id;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final brand = _brands[id];
    final background = brand?.background ?? colors.surfaceContainerHighest;
    return IconButton(
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: background,
        disabledBackgroundColor: background,
        fixedSize: const Size.square(48),
        side: switch (brand?.border) {
          final border? => BorderSide(color: border),
          _ => null,
        },
      ),
      onPressed: onPressed,
      icon: brand == null
          ? ExcludeSemantics(child: Text(label.characters.first))
          : CustomPaint(
              size: Size.square(brand.size),
              painter: _MarkPainter(brand),
            ),
    );
  }
}
