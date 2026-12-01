import 'package:web/web.dart' as web;

Future<bool> triggerModelDownload(String url, String fileName) async {
  if (url.isEmpty) return false;
  var targetUrl = url;
  // Supabase Storage mendukung ?download= untuk memaksa Content-Disposition: attachment
  if (url.startsWith('http') && !url.contains('download=')) {
    final sep = url.contains('?') ? '&' : '?';
    targetUrl = '$url${sep}download=${Uri.encodeComponent(fileName)}';
  }
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = targetUrl;
  anchor.download = fileName;
  anchor.style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  return true;
}
