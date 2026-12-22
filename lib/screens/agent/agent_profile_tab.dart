import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../auth/change_password_screen.dart';
import 'agent_collections_screen.dart';

/// Agent profile, commission statement and settings.
class AgentProfileTab extends StatefulWidget {
  const AgentProfileTab({super.key});

  @override
  State<AgentProfileTab> createState() => _AgentProfileTabState();
}

class _AgentProfileTabState extends State<AgentProfileTab> {
  m.CommissionSummary? _commission;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await Api.agent.commission();
      if (!mounted) return;
      setState(() {
        _commission = c;
        _loading = false;
      });
    } catch (_) {
      // Commission is supplementary; the rest of the screen still works.
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final agent = session.agent;

    if (agent == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: RefreshIndicator(
        onRefresh: () async {
          await session.refreshProfile();
          await _load();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _header(agent),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_commission != null)
              _commissionCard(_commission!),
            const SizedBox(height: 16),
            _actions(context, session),
            const SizedBox(height: 24),
            Center(
              child: Text(
                '${session.config.appName} Agent • v1.0.0',
                style: const TextStyle(color: Colors.black38, fontSize: 12),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _header(m.Agent a) {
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
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.gold.withValues(alpha: 0.2),
            backgroundImage: a.image != null ? NetworkImage(a.image!) : null,
            child: a.image == null
                ? const Icon(
                    Icons.badge_outlined,
                    color: AppColors.goldLight,
                    size: 28,
                  )
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '+91 ${a.phone}',
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 8),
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
                    a.agentCode,
                    style: const TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _commissionCard(m.CommissionSummary c) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Commission',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Text(
                  '${c.commissionPercent.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DetailRow('Total collected', Fmt.money(c.collectedTotal)),
            DetailRow('Commission earned', Fmt.money(c.earned)),
            DetailRow('Already paid', Fmt.money(c.paid)),
            const Divider(height: 20),
            DetailRow(
              'Pending payout',
              Fmt.money(c.pending),
              bold: true,
              valueColor: c.pending > 0 ? AppColors.success : Colors.black87,
            ),

            if (c.payouts.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Recent payouts',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 6),
              for (final p in c.payouts.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${Fmt.dateShort(p.from)} – ${Fmt.dateShort(p.to)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                      Text(
                        Fmt.money(p.amount),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusChip(p.status, dense: true),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _actions(BuildContext context, Session session) {
    return Card(
      child: Column(
        children: [
          _tile(
            Icons.receipt_long_outlined,
            'All collections',
            'Everything you have collected',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AgentCollectionsScreen()),
            ),
          ),
          _tile(
            Icons.lock_outline,
            'Change password',
            null,
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
            ),
          ),
          _tile(
            Icons.logout,
            'Logout',
            null,
            () => _confirmLogout(context, session),
            danger: true,
          ),
        ],
      ),
    );
  }

  Widget _tile(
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
