import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import 'payment_screen.dart';

/// One joined scheme: progress, the installment schedule, and its payments.
class SchemeDetailScreen extends StatefulWidget {
  const SchemeDetailScreen({super.key, required this.schemeId});

  final int schemeId;

  @override
  State<SchemeDetailScreen> createState() => _SchemeDetailScreenState();
}

class _SchemeDetailScreenState extends State<SchemeDetailScreen> {
  m.MyScheme? _scheme;
  List<m.Installment> _installments = const [];
  List<m.Payment> _payments = const [];

  bool _loading = true;
  bool _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final d = await Api.customer.schemeDetail(widget.schemeId);
      if (!mounted) return;
      setState(() {
        _scheme = d.scheme;
        _installments = d.installments;
        _payments = d.payments;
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

  Future<void> _pay() async {
    final paid = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PaymentScreen(scheme: _scheme)),
    );

    if (paid == true) {
      _changed = true;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(_scheme?.schemeName ?? 'Scheme'),
            bottom: _loading || _error != null
                ? null
                : const TabBar(
                    indicatorColor: AppColors.gold,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white60,
                    tabs: [
                      Tab(text: 'Schedule'),
                      Tab(text: 'Payments'),
                    ],
                  ),
          ),
          floatingActionButton: (_scheme?.isActive ?? false)
              ? FloatingActionButton.extended(
                  // Several tabs stay alive at once; a shared hero tag breaks page transitions.
                  heroTag: null,
                  onPressed: _pay,
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.ink,
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Pay Now'),
                )
              : null,
          body: _body(),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final s = _scheme!;

    return Column(
      children: [
        _summary(s),
        Expanded(
          child: TabBarView(children: [_scheduleList(), _paymentsList()]),
        ),
      ],
    );
  }

  Widget _summary(m.MyScheme s) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.ink, Color(0xFF2E2716)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.accountNo,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              StatusChip(s.status, dense: true),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: s.progressFraction,
              minHeight: 9,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation(AppColors.gold),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${s.paidInstallments} of ${s.totalInstallments} installments paid',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _stat('Total paid', Fmt.moneyShort(s.totalPaid)),
              _stat('Gold', Fmt.gram(s.totalGram)),
              _stat('Maturity', Fmt.dateShort(s.maturityDate)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.goldLight,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _scheduleList() {
    if (_installments.isEmpty) {
      return const EmptyState(
        icon: Icons.event_note_outlined,
        title: 'No schedule yet',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: _installments.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final inst = _installments[i];
          final paid = inst.status.toUpperCase() == 'PAID';

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    height: 40,
                    width: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.forStatus(
                        inst.status,
                      ).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${inst.no}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.forStatus(inst.status),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Due ${Fmt.date(inst.dueDate)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          paid
                              ? 'Paid ${Fmt.money(inst.paidAmount)}'
                                    '${inst.gram > 0 ? '  •  ${Fmt.gram(inst.gram)}' : ''}'
                              : 'Balance ${Fmt.money(inst.balance)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Fmt.moneyShort(inst.amount),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      StatusChip(inst.status, dense: true),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _paymentsList() {
    if (_payments.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No payments yet',
        message: 'Your payments against this scheme will appear here.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: _payments.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) => PaymentTile(payment: _payments[i]),
      ),
    );
  }
}

/// A single payment row, shared by the scheme detail and the Payments tab.
class PaymentTile extends StatelessWidget {
  const PaymentTile({
    super.key,
    required this.payment,
    this.showCustomer = false,
  });

  final m.Payment payment;
  final bool showCustomer;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.forStatus(
                  payment.status,
                ).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                payment.isApproved
                    ? Icons.check
                    : payment.isRejected
                    ? Icons.close
                    : Icons.schedule,
                size: 18,
                color: AppColors.forStatus(payment.status),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showCustomer && payment.customerName != null)
                    Text(
                      payment.customerName!,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  Text(
                    payment.receiptNo,
                    style: TextStyle(
                      fontWeight: showCustomer
                          ? FontWeight.w500
                          : FontWeight.w800,
                      fontSize: showCustomer ? 12 : 14,
                      color: showCustomer ? Colors.black54 : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${Fmt.date(payment.date)}  •  ${payment.mode}'
                    '${payment.gram > 0 ? '  •  ${Fmt.gram(payment.gram)}' : ''}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.black54,
                    ),
                  ),
                  if (payment.txnRef != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Ref ${payment.txnRef}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black38,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Fmt.money(payment.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 5),
                StatusChip(payment.status, dense: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
