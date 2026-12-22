import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Support-only screen for checking or recovering the production API address.
class ServerSettingsScreen extends StatefulWidget {
  const ServerSettingsScreen({super.key});

  @override
  State<ServerSettingsScreen> createState() => _ServerSettingsScreenState();
}

class _ServerSettingsScreenState extends State<ServerSettingsScreen> {
  late final TextEditingController _controller;
  bool _testing = false;
  bool? _reachable;

  /// The production address shipped with the Play Store build.
  static const _presets = <(String, String, String)>[
    (
      'Thooba production',
      'https://thoobajewellerry.in/thooba/api/v1',
      'Secure live server',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ApiClient.instance.baseUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final url = ApiClient.normalizeBaseUrl(_controller.text);

    setState(() {
      _testing = true;
      _reachable = null;
    });

    final ok = await ApiClient.instance.ping(url);

    if (!mounted) return;
    setState(() {
      _testing = false;
      _reachable = ok;
      _controller.text = url;
    });

    showSnack(
      context,
      ok
          ? 'Connected. The server answered at $url'
          : 'No response from $url. Check the address and internet connection.',
      error: !ok,
    );
  }

  Future<void> _save() async {
    final url = ApiClient.normalizeBaseUrl(_controller.text);
    await ApiClient.instance.setBaseUrl(url);

    if (!mounted) return;
    showSnack(context, 'Server address saved');
    Navigator.pop(context, true);
  }

  Future<void> _reset() async {
    await Prefs.instance.remove(Prefs.kBaseUrl);
    if (!mounted) return;
    setState(() {
      _controller.text = ApiClient.defaultBaseUrl;
      _reachable = null;
    });
    showSnack(context, 'Reset to the built-in address');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Server Settings'),
        actions: [
          TextButton(
            onPressed: _reset,
            child: const Text('Reset', style: TextStyle(color: Colors.white70)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'API address',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 6),
          const Text(
            'Point the app at your Laravel backend. You can type just the host '
            'and folder — "/api/v1" is added automatically.',
            style: TextStyle(color: Colors.black54, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: 'https://thoobajewellerry.in/thooba',
              prefixIcon: const Icon(Icons.dns_outlined),
              suffixIcon: _reachable == null
                  ? null
                  : Icon(
                      _reachable! ? Icons.check_circle : Icons.error,
                      color: _reachable! ? AppColors.success : AppColors.danger,
                    ),
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _testing ? null : _test,
                  icon: _testing
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check),
                  label: Text(_testing ? 'Testing...' : 'Test'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 28),
          const Text(
            'Quick presets',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 8),

          for (final (label, url, hint) in _presets)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(
                      url,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      hint,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black45,
                      ),
                    ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() {
                  _controller.text = url;
                  _reachable = null;
                }),
              ),
            ),

          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.goldDark),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'On a real phone the address must be your computer\'s LAN IP '
                    '(run "ipconfig"), not localhost. Both devices need to be on '
                    'the same WiFi, and Windows Firewall must allow port 8080.',
                    style: TextStyle(fontSize: 12, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
