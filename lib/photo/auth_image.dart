import 'dart:async';
import 'dart:ui' show ImmutableBuffer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../api/api_client.dart';

/// 서버의 사진을 로그인 토큰과 함께 받아 보여 줍니다(회원만 보는 게시판의 사진도 보이게).
/// 다른 사이트의 사진에는 토큰을 보내지 않습니다.
///
/// 스크롤하는 화면에서는 한 화면 거리 안으로 가까이 왔을 때 받습니다(사진이 많은 글을
/// 열 때 안 볼 사진까지 받지 않게).
class AuthImage extends StatefulWidget {
  const AuthImage(this.url,
      {super.key,
      required this.api,
      this.label,
      this.cover = false,
      this.size});

  final String url;
  final ApiClient api;

  /// 낭독기가 읽을 설명(사진 설명이나 파일 이름).
  final String? label;

  /// 정해진 자리를 사진으로 꽉 채웁니다(목록의 작은 사진). 아니면 사진 전체를 보입니다.
  final bool cover;

  /// 서버가 알려 준 사진의 크기. 받기 전부터 그 모양대로 자리를 잡아, 사진이 와도 아래 글이
  /// 밀리지 않고 아직 먼 사진을 가까운 줄 알고 받지 않습니다.
  final Size? size;

  @override
  State<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends State<AuthImage> {
  /// 사진을 다 받아 높이가 바뀔 때마다 알립니다. 스크롤하지 않아도 아래 사진이
  /// 가까워질 수 있어, 기다리는 사진이 자리를 다시 봅니다.
  static final _moved = ValueNotifier(0);

  Uint8List? _ready;
  Future<Uint8List>? _loading;
  ScrollPosition? _position;
  bool _waiting = false;
  bool _checking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    final first = _ready == null && _loading == null && !_waiting;
    if (position != _position) {
      final waiting = _waiting;
      _stopWaiting();
      _position = position;
      if (waiting) _wait();
    }
    if (first) _load();
  }

  @override
  void didUpdateWidget(AuthImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _stopWaiting();
      _load();
    }
  }

  @override
  void dispose() {
    _stopWaiting();
    super.dispose();
  }

  /// 받아 둔 사진이 있으면 바로 쓰고(스크롤로 벗어났다 돌아올 때), 없을 때만 서버에 묻습니다.
  void _load() {
    _ready = widget.api.photo(widget.url);
    _loading = null;
    if (_ready != null) return;
    _position == null ? _ask() : _wait();
  }

  void _ask() {
    final photo = widget.api.loadPhoto(widget.url);
    _loading = photo;
    photo.then((_) => _moved.value++, onError: (_) => _moved.value++);
  }

  void _wait() {
    if (_position == null) return _ask();
    _waiting = true;
    _position!.addListener(_checkSoon);
    _moved.addListener(_checkSoon);
    _checkSoon();
  }

  void _stopWaiting() {
    if (!_waiting) return;
    _waiting = false;
    _position?.removeListener(_checkSoon);
    _moved.removeListener(_checkSoon);
  }

  /// 이번 화면이 다 그려진 뒤의 자리로 봅니다.
  void _checkSoon() {
    if (_checking) return;
    _checking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checking = false;
      if (!mounted || !_waiting || !_near()) return;
      _stopWaiting();
      setState(_ask);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  bool _near() {
    final box = context.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (box is! RenderBox || !box.hasSize || viewport == null) return true;
    // 휙 넘기는 동안 지나가는 사진은 받지 않습니다.
    if (Scrollable.recommendDeferredLoadingForContext(context)) return false;
    final place = box.localToGlobal(Offset.zero, ancestor: viewport);
    final screen = _position!.viewportDimension;
    final (start, size) = _position!.axis == Axis.vertical
        ? (place.dy, box.size.height)
        : (place.dx, box.size.width);
    return start + size > -screen && start < screen * 2;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_waiting) return _placed(_box(theme));
    return FutureBuilder<Uint8List>(
      future: _loading,
      initialData: _ready,
      builder: (context, snap) {
        if (snap.hasError) return _failed(theme);
        if (!snap.hasData) {
          return _placed(_box(theme, child: const CircularProgressIndicator()));
        }
        return _placed(Image.memory(
          snap.data!,
          fit: widget.cover ? BoxFit.cover : BoxFit.contain,
          semanticLabel: widget.label,
          errorBuilder: (_, __, ___) => _failed(theme),
        ));
      },
    );
  }

  /// 크기를 아는 사진의 자리: 원래 크기보다 키우지 않고, 폭이 모자라면 모양 그대로 줄입니다.
  Widget _placed(Widget child) => switch (widget.size) {
        final size? when !size.isEmpty => ConstrainedBox(
            constraints: BoxConstraints(maxWidth: size.width),
            child: AspectRatio(aspectRatio: size.aspectRatio, child: child)),
        _ => child,
      };

  /// 사진이 오기 전의 자리.
  Widget _box(ThemeData theme, {Widget? child}) => Container(
        height: 160,
        alignment: Alignment.center,
        color: theme.colorScheme.surfaceContainerHighest,
        child: child,
      );

  Widget _failed(ThemeData theme) => Container(
        height: 80,
        alignment: Alignment.center,
        color: theme.colorScheme.surfaceContainerHighest,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, color: theme.disabledColor),
            if (!widget.cover) ...[
              const SizedBox(width: 8),
              Flexible(
                  child: Text('사진을 불러오지 못했습니다.',
                      style: theme.textTheme.bodySmall)),
            ],
          ],
        ),
      );
}

/// 글 속 사진: 누르면 같은 사진을 화면 가득 엽니다(이미 받은 것이라 다시 받지 않음).
class TapPhoto extends StatelessWidget {
  const TapPhoto(this.url,
      {super.key,
      required this.api,
      required this.label,
      this.cover = false,
      this.size});

  final String url;
  final ApiClient api;
  final String label;

  /// 놓인 자리를 가득 채움(나란히 놓은 사진).
  final bool cover;

  /// [AuthImage.size].
  final Size? size;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        onTapHint: '크게 보기',
        child: InkWell(
          onTap: () => showPhoto(context, api, url, label),
          child:
              AuthImage(url, api: api, label: label, cover: cover, size: size),
        ),
      );
}

/// 사진을 화면 가득 엽니다(두 손가락으로 키움).
Future<void> showPhoto(
        BuildContext context, ApiClient api, String url, String label) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(
          child: InteractiveViewer(
              maxScale: 8, child: AuthImage(url, api: api, label: label)),
        ),
      ),
    ));

/// 서버가 준 사진의 폭과 높이. 하나라도 없으면 null.
Size? photoSize(Object? width, Object? height) => width is num && height is num
    ? Size(width.toDouble(), height.toDouble())
    : null;

/// 서버의 그림을 [ApiClient.loadPhoto]로 받아 [Image]에 넣는 것. 닉네임 아이콘처럼 작은 그림에 씁니다(기기에 둔 것은
/// 다시 받지 않음).
class ServerPicture extends ImageProvider<ServerPicture> {
  const ServerPicture(this.api, this.url);

  final ApiClient api;
  final String url;

  @override
  Future<ServerPicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
          ServerPicture key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_load(decode));

  Future<ImageInfo> _load(ImageDecoderCallback decode) async {
    try {
      final bytes = api.photo(url) ?? await api.loadPhoto(url);
      final codec = await decode(await ImmutableBuffer.fromUint8List(bytes));
      return ImageInfo(image: (await codec.getNextFrame()).image);
    } catch (_) {
      // 실패한 것은 기억하지 않고 다음에 다시 받습니다.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ServerPicture && other.api == api && other.url == url;

  @override
  int get hashCode => Object.hash(api, url);
}
