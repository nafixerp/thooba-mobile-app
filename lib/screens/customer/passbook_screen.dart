import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';

/// The customer's ledger statement, straight from the accounting daybook.
class PassbookScreen extends StatefulWidget {
  const PassbookScreen({super.key});

  @override
  State<PassbookScreen> createState() => _PassbookScreenState();
}

class _PassbookScreenState extends State<PassbookScreen> {
  List<m.PassbookLine> _lines = const [];
  double _opening = 0;
  double _closing = 0;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final d = await Api.customer.passbook();
      if (!mounted) return;
      setState(() {
        _lines = d.lines;
        _opening = d.opening;
        _closing = d.closing;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Passbook')),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_lines.isEmpty) {
      return const EmptyState(
        icon: Icons.menu_book_outlined,
        title: 'Your passbook is empty',
        message: 'Approved payments appear here as ledger entries.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Opening',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    Text(
                      Fmt.money(_opening),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Closing balance',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    Text(
                      Fmt.money(_closing),
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          for (final line in _lines)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            line.particulars,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Text(
                          Fmt.money(line.balance),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          Fmt.date(line.date),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.black45,
                          ),
                        ),
                        if (line.voucherNo != null) ...[
                          const Text(
                            '  •  ',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.black26,
                            ),
                          ),
                          Text(
                            line.voucherNo!,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.black45,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (line.credit > 0)
                          Text(
                            '+ ${Fmt.money(line.credit)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.success,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (line.debit > 0)
                          Text(
                            '- ${Fmt.money(line.debit)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.danger,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
