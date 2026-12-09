import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/language_service.dart';
import '../theme/tokens.dart';

/// A web page a reply linked to, opened inside the app. The URL is the one the
/// reply carried; nothing here goes through the relay.
class LinkViewScreen extends StatefulWidget {
  const LinkViewScreen({super.key, required this.url});
  final String url;

  @override
  State<LinkViewScreen> createState() => _LinkViewScreenState();
}

class _LinkViewScreenState extends State<LinkViewScreen> {
  late final WebViewController _web;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final host = Uri.tryParse(widget.url)?.host ?? widget.url;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(host,
            style: TextStyle(color: c.textPrimary, fontSize: 15),
            overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: tr('Chép liên kết', 'Copy link'),
            icon: const Icon(Icons.link),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: widget.url));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(tr('Đã chép liên kết', 'Link copied'))));
            },
          ),
        ],
        bottom: _progress < 100
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(
                    value: _progress / 100, minHeight: 2, color: c.accent),
              )
            : null,
      ),
      body: WebViewWidget(controller: _web),
    );
  }
}
