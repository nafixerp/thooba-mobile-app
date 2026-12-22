import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme.dart';

/// The bank's payment page (Omniware / HDFC), shown inside the app instead of
/// an outside browser.
///
/// Pops with `true` once the bank has sent the customer back to our return
/// page (paid or not: the caller asks the server for the result), and with
/// `false` when the customer closes it first.
class GatewayWebViewScreen extends StatefulWidget {
  const GatewayWebViewScreen({super.key, required this.url, this.title});

  final String url;
  final String? title;

  @override
  State<GatewayWebViewScreen> createState() => _GatewayWebViewScreenState();
}

class _GatewayWebViewScreenState extends State<GatewayWebViewScreen> {
  late final WebViewController _web;
  int _progress = 0;
  bool _done = false;

  /// Where the bank sends the customer when the payment is over.
  static bool _isReturnPage(String url) =>
      url.contains('/pay/omniware/return') || url.contains('/pay/hdfc/return');

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onNavigationRequest: _onNavigation,
          onPageFinished: (url) {
            // Our return page has now recorded the result on the server.
            if (_isReturnPage(url)) _finish(true);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  /// Web pages load here; UPI and other app links open the app itself
  /// (GPay, PhonePe, Paytm ...), and the customer comes back to this page.
  NavigationDecision _onNavigation(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;

    if (uri.scheme == 'http' ||
        uri.scheme == 'https' ||
        uri.scheme == 'about') {
      return NavigationDecision.navigate;
    }

    _openApp(request.url);
    return NavigationDecision.prevent;
  }

  Future<void> _openApp(String url) async {
    var target = url;

    // Android "intent://...#Intent;scheme=upi;package=...;end" links: the
    // WebView cannot open these, so rebuild the plain app link.
    if (url.startsWith('intent://')) {
      final hash = url.indexOf('#Intent;');
      final body = url.substring(
        'intent://'.length,
        hash < 0 ? url.length : hash,
      );
      final scheme =
          RegExp(r';scheme=([^;]+)').firstMatch(url)?.group(1) ?? 'upi';
      target = '$scheme://$body';
    }

    final ok = await launchUrl(
      Uri.parse(target),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);

    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'That payment app is not installed. Choose another option on the page.',
          ),
        ),
      );
    }
  }

  void _finish(bool returned) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(returned);
  }

  /// Back steps back inside the bank's pages; on the first page it asks
  /// before leaving, since a payment may be under way.
  Future<void> _onBack() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
      return;
    }
    if (!mounted) return;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave the payment?'),
        content: const Text(
          'If you have already paid, stay on this page until it finishes. '
          'If money was deducted, it will still be added to your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (leave == true) _finish(false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title ?? 'Secure payment'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Close',
            onPressed: _onBack,
          ),
          bottom: _progress < 100
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(
                    value: _progress / 100,
                    minHeight: 3,
                    color: AppColors.gold,
                    backgroundColor: Colors.transparent,
                  ),
                )
              : null,
        ),
        body: WebViewWidget(controller: _web),
      ),
    );
  }
}
