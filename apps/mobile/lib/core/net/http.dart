import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Minimal HTTP response, so tests can fake the network.
typedef HttpResult = ({int status, String body});

/// Sends one request. The default uses `dart:io`.
typedef HttpTransport = Future<HttpResult> Function(
  String method,
  Uri url,
  Map<String, String> headers,
  String? body,
);

/// `dart:io` transport with a 90 s budget per request.
Future<HttpResult> ioTransport(
  String method,
  Uri url,
  Map<String, String> headers,
  String? body,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.openUrl(method, url);
    headers.forEach(req.headers.set);
    if (body != null) req.add(utf8.encode(body));
    final res = await req.close().timeout(const Duration(seconds: 90));
    final text = await res.transform(utf8.decoder).join();
    return (status: res.statusCode, body: text);
  } finally {
    client.close(force: true);
  }
}
