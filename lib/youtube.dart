/// YouTube bağlantısından video kimliğini çıkarır.
/// Desteklenenler: watch?v=ID, youtu.be/ID, /live/ID, /embed/ID, /shorts/ID ya da yalnız ID.
String? parseYoutubeId(String input) {
  final s = input.trim();
  final bare = RegExp(r'^[A-Za-z0-9_-]{11}$');
  if (bare.hasMatch(s)) return s;
  final uri = Uri.tryParse(s.startsWith('http') ? s : 'https://$s');
  if (uri == null) return null;
  final v = uri.queryParameters['v'];
  if (v != null && bare.hasMatch(v)) return v;
  final segs = uri.pathSegments.where((e) => e.isNotEmpty).toList();
  if (uri.host.endsWith('youtu.be') && segs.isNotEmpty && bare.hasMatch(segs.first)) {
    return segs.first;
  }
  for (var i = 0; i < segs.length - 1; i++) {
    if (const {'live', 'embed', 'shorts', 'v'}.contains(segs[i]) && bare.hasMatch(segs[i + 1])) {
      return segs[i + 1];
    }
  }
  return null;
}
