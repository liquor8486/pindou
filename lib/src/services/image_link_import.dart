import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

Uri sharedImageUri(String text) {
  final match = RegExp(
    r'''https://[^\s<>"'，。！）》]+''',
    caseSensitive: false,
  ).firstMatch(text);
  final uri = Uri.tryParse(match?.group(0) ?? '');
  if (uri == null ||
      uri.scheme != 'https' ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443) {
    throw const FormatException('请粘贴公开的 HTTPS 图片链接或分享链接。');
  }
  return uri;
}

Uri? sharedPageImage(String html, Uri page) {
  for (final tag in RegExp(
    r'<meta\b[^>]*>',
    caseSensitive: false,
  ).allMatches(html)) {
    final attrs = {
      for (final a in RegExp(
        r'''([\w:-]+)\s*=\s*(["'])(.*?)\2''',
        dotAll: true,
      ).allMatches(tag[0]!))
        a[1]!.toLowerCase(): a[3]!,
    };
    final prop = (attrs['property'] ?? attrs['name'])?.toLowerCase();
    if ((prop == 'og:image' || prop == 'twitter:image') &&
        attrs['content']?.isNotEmpty == true) {
      return page.resolve(attrs['content']!.replaceAll('&amp;', '&'));
    }
  }
  return null;
}

bool _public(InternetAddress addr) {
  final b = addr.rawAddress;
  if (b.length != 4) return false;
  return !([0, 10, 127].contains(b[0]) ||
      b[0] >= 224 ||
      b[0] == 100 && b[1] >= 64 && b[1] <= 127 ||
      b[0] == 169 && b[1] == 254 ||
      b[0] == 172 && b[1] >= 16 && b[1] <= 31 ||
      b[0] == 192 && (b[1] == 168 || b[1] == 0) ||
      b[0] == 198 && (b[1] == 18 || b[1] == 19));
}

Future<Uint8List> importImageLink(Uri initial) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..findProxy = (_) => 'DIRECT';
  // Pin the checked public address; do not send credentials or cookies.
  client.connectionFactory = (uri, proxy, port) async {
    final ips = await InternetAddress.lookup(
      uri.host,
      type: InternetAddressType.IPv4,
    );
    if (ips.isEmpty || ips.any((a) => !_public(a))) {
      throw const FormatException('链接导入仅支持公开网站。');
    }
    return Socket.startConnect(ips.first, uri.port);
  };
  Future<Uint8List> read() async {
    var uri = initial;
    bool pageRead = false;
    for (var hop = 0; hop < 6; hop++) {
      if (uri.scheme != 'https' ||
          uri.userInfo.isNotEmpty ||
          uri.port != 443 ||
          uri.host.isEmpty) {
        throw const FormatException('只支持公开 HTTPS 链接。');
      }
      final req = await client.getUrl(uri);
      req.followRedirects = false;
      final res = await req.close();
      if ([301, 302, 303, 307, 308].contains(res.statusCode)) {
        final to = res.headers.value('location');
        if (to == null) break;
        uri = uri.resolve(to);
        continue;
      }
      if (res.statusCode != 200) {
        throw const FormatException('网站未返回公开图片，请保存原图后从相册导入。');
      }
      final type = res.headers.contentType?.mimeType ?? '';
      final html = type == 'text/html';
      if (html && pageRead) break;
      if (!html &&
          !type.startsWith('image/') &&
          type != 'application/octet-stream') {
        break;
      }
      final limit = html ? 1024 * 1024 : 30 * 1024 * 1024;
      if (res.contentLength > limit) {
        throw const FormatException('链接内容过大，请改用本地图片。');
      }
      final buf = BytesBuilder(copy: false);
      await for (final part in res) {
        if (buf.length + part.length > limit) {
          throw const FormatException('链接内容过大，请改用本地图片。');
        }
        buf.add(part);
      }
      final bytes = buf.takeBytes();
      if (!html) return bytes;
      final img = sharedPageImage(
        utf8.decode(bytes, allowMalformed: true),
        uri,
      );
      if (img == null) break;
      pageRead = true;
      uri = img;
    }
    throw const FormatException('没有找到公开图片。视频、需登录的分享页请先保存图纸，再从相册导入。');
  }

  try {
    return await read().timeout(const Duration(seconds: 30));
  } finally {
    client.close(force: true);
  }
}
