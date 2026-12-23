import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../auth/change_password_screen.dart';
import 'passbook_screen.dart';
import 'points_screen.dart';

/// Profile, account details and app settings.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final customer = session.customer;

    if (customer == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: RefreshIndicator(
        onRefresh: session.refreshProfile,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _header(customer),
            const SizedBox(height: 16),
            _accountCard(customer),
            const SizedBox(height: 16),
            _SpecialDaysCard(customer: customer),
            const SizedBox(height: 16),
            _AddressCard(customer: customer),
            const SizedBox(height: 16),
            _NomineeCard(customer: customer),
            const SizedBox(height: 16),
            _actions(context, session, customer),
            const SizedBox(height: 24),
            Center(
              child: Text(
                '${session.config.appName} • v1.0.0',
                style: const TextStyle(color: Colors.black38, fontSize: 12),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _header(m.Customer c) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.ink, Color(0xFF2E2716)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          _ProfileAvatar(customer: c),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '+91 ${c.phone}',
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        c.regNo,
                        style: const TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (c.kycStatus != null) ...[
                      const SizedBox(width: 8),
                      StatusChip(c.kycStatus!, dense: true),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountCard(m.Customer c) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Account',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            DetailRow('Total paid', Fmt.money(c.walletAmount), bold: true),
            DetailRow('Gold saved', Fmt.gram(c.totalGram)),
            DetailRow('Reward points', c.points.toStringAsFixed(0)),
            DetailRow('Active schemes', '${c.activeSchemes}'),
            if (c.email != null) DetailRow('Email', c.email!),
            if (c.district != null) DetailRow('District', c.district!),
            DetailRow('Member since', Fmt.date(c.joinDate)),
            if (c.agentName != null) ...[
              const Divider(height: 24),
              DetailRow('Your agent', c.agentName!),
              if (c.agentPhone != null)
                DetailRow('Agent contact', c.agentPhone!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _actions(BuildContext context, Session session, m.Customer c) {
    return Card(
      child: Column(
        children: [
          _tile(
            context,
            Icons.menu_book_outlined,
            'Passbook',
            'Your full ledger statement',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PassbookScreen()),
            ),
          ),
          _tile(
            context,
            Icons.stars_outlined,
            'Reward points',
            'Balance, history and referrals',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PointsScreen()),
            ),
          ),
          _tile(
            context,
            Icons.lock_outline,
            'Change password',
            null,
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
            ),
          ),
          if (session.config.supportPhone != null)
            _tile(
              context,
              Icons.support_agent_outlined,
              'Contact support',
              session.config.supportPhone,
              () => launchUrl(Uri.parse('tel:${session.config.supportPhone}')),
            ),
          _tile(
            context,
            Icons.logout,
            'Logout',
            null,
            () => _confirmLogout(context, session),
            danger: true,
          ),
          _tile(
            context,
            Icons.delete_forever_outlined,
            'Delete account',
            null,
            () => _requestAccountDeletion(context, c),
            danger: true,
          ),
        ],
      ),
    );
  }

  static const _deletionEmail = 'thoobajewellery916@gmail.com';
  static final _deletionPage = Uri.parse(
    'https://thoobajewellerry.in/thooba/delete-account',
  );

  /// Starts an account deletion request from inside the app, as App Store
  /// rules require. The shop confirms it with the customer and deletes the
  /// account within 30 days (see the deletion page for details).
  Future<void> _requestAccountDeletion(
    BuildContext context,
    m.Customer c,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account'),
        content: const Text(
          'This sends us a request to permanently delete your account and '
          'personal data. We confirm it with you by phone or OTP and delete '
          'the account within 30 days. Records we must keep by law (payments, '
          'invoices) are kept only for that period.',
        ),
        actions: [
          TextButton(
            onPressed: () => launchUrl(
              _deletionPage,
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('Details'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Request deletion'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final mail = Uri(
      scheme: 'mailto',
      path: _deletionEmail,
      query: _encodeQuery({
        'subject': 'Delete my account',
        'body':
            'Please delete my Thooba account.\n\n'
            'Name: ${c.name}\n'
            'Registered mobile: ${c.phone}\n'
            'Customer no: ${c.regNo}\n',
      }),
    );
    final sent = await launchUrl(mail).catchError((_) => false);
    if (!sent) {
      await launchUrl(_deletionPage, mode: LaunchMode.externalApplication);
    }
  }

  static String _encodeQuery(Map<String, String> params) => params.entries
      .map(
        (e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
      )
      .join('&');

  Widget _tile(
    BuildContext context,
    IconData icon,
    String title,
    String? subtitle,
    VoidCallback onTap, {
    bool danger = false,
  }) {
    final color = danger ? AppColors.danger : AppColors.ink;

    return ListTile(
      leading: Icon(icon, color: color, size: 22),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: color,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: danger
          ? null
          : const Icon(Icons.chevron_right, color: Colors.black26),
      onTap: onTap,
    );
  }

  Future<void> _confirmLogout(BuildContext context, Session session) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (ok == true) await session.signOut();
  }
}

/// The customer's photo, or their initial. Tap it to take or choose a new one.
class _ProfileAvatar extends StatefulWidget {
  const _ProfileAvatar({required this.customer});

  final m.Customer customer;

  @override
  State<_ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<_ProfileAvatar> {
  bool _uploading = false;
  bool _imageFailed = false;

  @override
  void didUpdateWidget(covariant _ProfileAvatar old) {
    super.didUpdateWidget(old);
    if (old.customer.photo != widget.customer.photo) _imageFailed = false;
  }

  Future<void> _choose() async {
    if (_uploading) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Profile photo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 800,
        maxHeight: 800,
        preferredCameraDevice: CameraDevice.front,
      );
    } catch (e) {
      if (mounted)
        showSnack(context, 'Could not open the picker: $e', error: true);
      return;
    }
    if (file == null || !mounted) return;

    setState(() => _uploading = true);
    try {
      final updated = await Api.auth.uploadPhoto(file.path);
      if (!mounted) return;
      context.read<Session>().updateCustomer(updated);
      showSnack(context, 'Profile photo updated');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    final showPhoto = c.photo != null && !_imageFailed;

    return GestureDetector(
      onTap: _choose,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.gold.withValues(alpha: 0.2),
            backgroundImage: showPhoto ? NetworkImage(c.photo!) : null,
            // A broken link falls back to the initial instead of a blank circle.
            onBackgroundImageError: showPhoto
                ? (_, __) {
                    if (mounted) setState(() => _imageFailed = true);
                  }
                : null,
            child: _uploading
                ? const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.goldLight,
                    ),
                  )
                : showPhoto
                ? null
                : Text(
                    c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.gold,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ink, width: 2),
              ),
              child: const Icon(
                Icons.camera_alt,
                size: 13,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Birthday and wedding anniversary, so the shop can send wishes.
class _SpecialDaysCard extends StatefulWidget {
  const _SpecialDaysCard({required this.customer});

  final m.Customer customer;

  @override
  State<_SpecialDaysCard> createState() => _SpecialDaysCardState();
}

class _SpecialDaysCardState extends State<_SpecialDaysCard> {
  bool _saving = false;

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> _pick({required bool anniversary}) async {
    final now = DateTime.now();
    final current = DateTime.tryParse(
      (anniversary ? widget.customer.anniversaryDate : widget.customer.dob) ??
          '',
    );
    final picked = await showDatePicker(
      context: context,
      initialDate:
          current ?? DateTime(now.year - (anniversary ? 10 : 30), now.month),
      firstDate: DateTime(1920),
      lastDate: anniversary ? now : now.subtract(const Duration(days: 1)),
      helpText: anniversary ? 'Wedding anniversary' : 'Date of birth',
    );
    if (picked == null || !mounted) return;

    setState(() => _saving = true);
    try {
      final updated = await Api.auth.updateProfile({
        anniversary ? 'anniversary_date' : 'dob': _ymd(picked),
      });
      if (!mounted) return;
      context.read<Session>().updateCustomer(updated);
      showSnack(context, 'Saved');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _row(String label, IconData icon, String? value, bool anniversary) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.gold),
      title: Text(label),
      subtitle: Text(value == null ? 'Tap to add' : Fmt.date(value)),
      trailing: const Icon(Icons.edit_calendar_outlined, size: 20),
      onTap: _saving ? null : () => _pick(anniversary: anniversary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Special days',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
                if (_saving)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            const Text(
              'We send you wishes on these days.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            _row('Birthday', Icons.cake_outlined, c.dob, false),
            _row(
              'Wedding anniversary',
              Icons.favorite_border,
              c.anniversaryDate,
              true,
            ),
          ],
        ),
      ),
    );
  }
}

/// The customer's postal address, set at registration and changeable here.
class _AddressCard extends StatefulWidget {
  const _AddressCard({required this.customer});

  final m.Customer customer;

  @override
  State<_AddressCard> createState() => _AddressCardState();
}

class _AddressCardState extends State<_AddressCard> {
  bool _saving = false;

  Future<void> _edit() async {
    final address = TextEditingController(text: widget.customer.address ?? '');
    final pincode = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your address'),
        scrollable: true,
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: address,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  hintText: 'House name, street, place',
                ),
                validator: (v) => (v ?? '').trim().length < 8
                    ? 'Please give the full address'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: pincode,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'Pincode',
                  helperText: 'Leave empty to keep the current one',
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  return s.isEmpty || s.length == 6
                      ? null
                      : 'Enter the 6-digit pincode';
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    final newAddress = address.text.trim();
    final newPincode = pincode.text.trim();
    // The controllers are left to the garbage collector: the dialog still
    // draws them during its closing animation, after showDialog returns.
    if (ok != true || !mounted) return;

    setState(() => _saving = true);
    try {
      final updated = await Api.auth.updateProfile({
        'address': newAddress,
        if (newPincode.isNotEmpty) 'pincode': newPincode,
      });
      if (!mounted) return;
      context.read<Session>().updateCustomer(updated);
      showSnack(context, 'Address saved');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    final address = (c.address ?? '').trim();
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        leading: const Icon(Icons.home_outlined, color: AppColors.gold),
        title: const Text(
          'Address',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        subtitle: Text(
          [
            if (address.isNotEmpty) address else 'Tap to add your address',
            if (c.district != null) c.district!,
          ].join('\n'),
          style: const TextStyle(height: 1.4),
        ),
        trailing: _saving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.edit_outlined, size: 20),
        onTap: _saving ? null : _edit,
      ),
    );
  }
}

/// The nominee: who receives the savings if something happens to the customer.
class _NomineeCard extends StatefulWidget {
  const _NomineeCard({required this.customer});

  final m.Customer customer;

  @override
  State<_NomineeCard> createState() => _NomineeCardState();
}

class _NomineeCardState extends State<_NomineeCard> {
  bool _saving = false;

  static const _relations = [
    'Spouse',
    'Father',
    'Mother',
    'Son',
    'Daughter',
    'Brother',
    'Sister',
    'Other',
  ];

  Future<void> _edit() async {
    final c = widget.customer;
    final name = TextEditingController(text: c.nomineeName ?? '');
    final phone = TextEditingController(text: c.nomineePhone ?? '');
    String? relation = _relations.contains(c.nomineeRelation)
        ? c.nomineeRelation
        : null;
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nominee'),
        scrollable: true,
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nominee name'),
                validator: (v) => (v ?? '').trim().length < 3
                    ? 'Enter the nominee\'s name'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: relation,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Relation'),
                items: [
                  for (final r in _relations)
                    DropdownMenuItem(value: r, child: Text(r)),
                ],
                onChanged: (v) => relation = v,
                validator: (v) => v == null ? 'Choose the relation' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Nominee mobile (optional)',
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  return s.isEmpty || s.length == 10
                      ? null
                      : 'Enter all 10 digits';
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    final fields = {
      'nominee_name': name.text.trim(),
      'nominee_relation': relation,
      'nominee_phone': phone.text.trim(),
    };
    // The controllers are left to the garbage collector: the dialog still
    // draws them during its closing animation, after showDialog returns.
    if (ok != true || !mounted) return;

    setState(() => _saving = true);
    try {
      final updated = await Api.auth.updateProfile(fields);
      if (!mounted) return;
      context.read<Session>().updateCustomer(updated);
      showSnack(context, 'Nominee saved');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    final name = (c.nomineeName ?? '').trim();
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        leading: const Icon(
          Icons.family_restroom_outlined,
          color: AppColors.gold,
        ),
        title: const Text(
          'Nominee',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        subtitle: Text(
          name.isEmpty
              ? 'Tap to add your nominee'
              : [
                  c.nomineeRelation == null
                      ? name
                      : '$name (${c.nomineeRelation})',
                  if ((c.nomineePhone ?? '').isNotEmpty) c.nomineePhone!,
                ].join('\n'),
          style: const TextStyle(height: 1.4),
        ),
        trailing: _saving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.edit_outlined, size: 20),
        onTap: _saving ? null : _edit,
      ),
    );
  }
}
