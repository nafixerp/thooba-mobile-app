import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';

/// Field collection. The agent picks a customer, one of their schemes, the
/// amount and the mode, and can attach a UPI screenshot as proof.
///
/// Collections are recorded as PENDING; the office approves them before they
/// hit the accounts, exactly like a customer-submitted payment.
class AgentCollectScreen extends StatefulWidget {
  const AgentCollectScreen({
    super.key,
    this.customerId,
    this.customerName,
    this.customerSchemeId,
    this.amount,
  });

  final int? customerId;
  final String? customerName;
  final int? customerSchemeId;
  final double? amount;

  @override
  State<AgentCollectScreen> createState() => _AgentCollectScreenState();
}

class _AgentCollectScreenState extends State<AgentCollectScreen> {
  final _amount = TextEditingController();
  final _txnRef = TextEditingController();
  final _remarks = TextEditingController();

  List<m.AgentCustomer> _customers = const [];
  List<m.MyScheme> _schemes = const [];

  m.AgentCustomer? _customer;
  m.MyScheme? _scheme;
  String _mode = 'CASH';
  XFile? _screenshot;

  bool _loading = true;
  bool _loadingSchemes = false;
  bool _busy = false;
  String? _error;

  static const _modes = ['CASH', 'UPI', 'BANK', 'CHEQUE', 'CARD'];

  @override
  void initState() {
    super.initState();

    if (widget.amount != null && widget.amount! > 0) {
      _amount.text = widget.amount!.toStringAsFixed(0);
    }

    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _txnRef.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final rows = await Api.agent.customers();

      if (!mounted) return;
      setState(() {
        _customers = rows;
        _loading = false;
        if (widget.customerId != null) {
          // Arrived from the due list with a customer already chosen.
          for (final c in rows) {
            if (c.id == widget.customerId) _customer = c;
          }
        }
      });

      if (_customer != null) await _loadSchemes(_customer!.id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadSchemes(int customerId) async {
    setState(() {
      _loadingSchemes = true;
      _schemes = const [];
      _scheme = null;
    });

    try {
      final d = await Api.agent.customerDetail(customerId);
      if (!mounted) return;

      final active = d.schemes.where((s) => s.isActive).toList();

      setState(() {
        _schemes = active;
        _loadingSchemes = false;

        // Prefer the scheme we were sent here for, else the only active one.
        for (final s in active) {
          if (s.id == widget.customerSchemeId) _scheme = s;
        }
        _scheme ??= active.length == 1 ? active.first : null;

        if (_scheme != null && _amount.text.isEmpty) {
          _amount.text = _scheme!.installmentAmount.toStringAsFixed(0);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingSchemes = false);
      showSnack(context, 'Could not load their schemes: $e', error: true);
    }
  }

  Future<void> _pickScreenshot(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1400,
      );
      if (file == null || !mounted) return;
      setState(() => _screenshot = file);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, 'Could not open the picker: $e', error: true);
    }
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;

    if (_customer == null) {
      showSnack(context, 'Choose the customer first', error: true);
      return;
    }

    if (amount <= 0) {
      showSnack(context, 'Enter the amount collected', error: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm collection'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DetailRow('Customer', _customer!.name),
            if (_scheme != null) DetailRow('Scheme', _scheme!.accountNo),
            DetailRow('Amount', Fmt.money(amount), bold: true),
            DetailRow('Mode', _mode),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Record'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);

    try {
      final payment = await Api.agent.collect(
        customerId: _customer!.id,
        amount: amount,
        mode: _mode,
        customerSchemeId: _scheme?.id,
        txnRef: _txnRef.text.trim(),
        remarks: _remarks.text.trim(),
        screenshotPath: _screenshot?.path,
      );

      if (!mounted) return;
      setState(() => _busy = false);

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(
            Icons.receipt_long,
            size: 44,
            color: AppColors.success,
          ),
          title: const Text('Collection recorded'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Fmt.money(payment.total),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              SelectableText('Receipt ${payment.receiptNo}'),
              const SizedBox(height: 12),
              const Text(
                'The office will approve it before it posts to the accounts. '
                'An SMS has been sent to the customer.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.45),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Collect Payment')),
      body: BusyOverlay(busy: _busy, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_customers.isEmpty) {
      return const EmptyState(
        icon: Icons.groups_outlined,
        title: 'No customers assigned',
        message: 'Register a customer before recording a collection.',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        DropdownButtonFormField<m.AgentCustomer>(
          initialValue: _customer,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Customer *',
            prefixIcon: Icon(Icons.person_outline),
          ),
          items: [
            for (final c in _customers)
              DropdownMenuItem(
                value: c,
                child: Text(
                  '${c.name} (${c.regNo})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (c) {
            setState(() => _customer = c);
            if (c != null) _loadSchemes(c.id);
          },
        ),
        const SizedBox(height: 14),

        if (_loadingSchemes)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: LinearProgressIndicator(),
          )
        else if (_customer != null && _schemes.isEmpty)
          _note(
            'This customer has no active scheme. The amount will be recorded '
            'as a direct payment.',
          )
        else if (_schemes.isNotEmpty)
          DropdownButtonFormField<m.MyScheme>(
            initialValue: _scheme,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Scheme',
              prefixIcon: Icon(Icons.savings_outlined),
            ),
            items: [
              for (final s in _schemes)
                DropdownMenuItem(
                  value: s,
                  child: Text(
                    '${s.accountNo} — ${s.schemeName}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (s) => setState(() {
              _scheme = s;
              if (s != null) {
                _amount.text = s.installmentAmount.toStringAsFixed(0);
              }
            }),
          ),

        const SizedBox(height: 14),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          decoration: const InputDecoration(
            labelText: 'Amount collected *',
            prefixText: '₹ ',
          ),
        ),

        const SizedBox(height: 18),
        const Text(
          'Payment mode',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final mode in _modes)
              ChoiceChip(
                label: Text(mode),
                selected: _mode == mode,
                onSelected: (_) => setState(() => _mode = mode),
                selectedColor: AppColors.gold.withValues(alpha: 0.25),
              ),
          ],
        ),

        if (_mode != 'CASH') ...[
          const SizedBox(height: 16),
          TextField(
            controller: _txnRef,
            decoration: const InputDecoration(
              labelText: 'Transaction / cheque reference',
              prefixIcon: Icon(Icons.tag),
            ),
          ),
          const SizedBox(height: 14),
          _screenshotPicker(),
        ],

        const SizedBox(height: 14),
        TextField(
          controller: _remarks,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Remarks (optional)',
            alignLabelWithHint: true,
          ),
        ),

        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : _submit,
          icon: const Icon(Icons.check),
          label: const Text('Record Collection'),
        ),
      ],
    );
  }

  Widget _screenshotPicker() {
    if (_screenshot != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _screenshot!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _screenshot = null),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickScreenshot(ImageSource.gallery),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
            icon: const Icon(Icons.image_outlined, size: 18),
            label: const Text('Attach proof'),
          ),
        ),
        if (!kIsWeb) ...[
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _pickScreenshot(ImageSource.camera),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text('Camera'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _note(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 17, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
