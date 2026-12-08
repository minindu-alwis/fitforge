import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/enums.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../auth/data/app_user.dart';
import '../../auth/view/login_screen.dart';
import '../../auth/view_model/auth_view_model.dart';

/// Profile and settings: training profile (saved to the server), units, sync and offline mode,
/// log out and delete account.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late AppUser _user;
  late final TextEditingController _name;
  late final TextEditingController _bodyWeight;
  late UserProfile _profile;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _user = context.read<AuthViewModel>().user!;
    _profile = _user.profile;
    _name = TextEditingController(text: _user.name);
    _bodyWeight = TextEditingController(
        text: _profile.bodyWeightKg == null ? '' : _profile.units.fromKg(_profile.bodyWeightKg!).toStringAsFixed(1));
  }

  @override
  void dispose() {
    _name.dispose();
    _bodyWeight.dispose();
    super.dispose();
  }

  void _change(UserProfile p) => setState(() {
        _profile = p;
        _dirty = true;
      });

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final bw = _bodyWeight.text.trim().isEmpty ? null : _profile.units.toKg(double.parse(_bodyWeight.text.replaceAll(',', '.')));
    final auth = context.read<AuthViewModel>();
    final ok = await auth.updateProfile(
      name: _name.text,
      profile: bw == null ? _profile.copyWith(clearBodyWeight: true) : _profile.copyWith(bodyWeightKg: bw),
    );
    if (!mounted) return;
    if (ok) setState(() => _dirty = false);
    showSnack(context, ok ? 'Profile saved' : (auth.error ?? 'Could not save'));
  }

  Future<void> _logout() async {
    final auth = context.read<AuthViewModel>();
    final pending = context.read<SyncService>().pendingCount;
    final ok = await confirmDialog(
      context,
      title: 'Log out?',
      message: pending > 0
          ? 'You have $pending change(s) that have not reached the server yet. They will be lost if you log out now. '
              'Go online and sync first to keep them.'
          : 'Your data is safely stored on the server. It will download again next time you log in.',
      confirmLabel: 'Log out',
      destructive: pending > 0,
    );
    if (!ok) return;
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    await auth.logout();
  }

  Future<void> _deleteAccount() async {
    final auth = context.read<AuthViewModel>();
    final ok = await confirmDialog(context,
        title: 'Delete account?',
        message: 'This permanently deletes your account, plans, workouts and custom exercises from the server.',
        confirmLabel: 'Delete forever');
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    if (await auth.deleteAccount()) {
      navigator.popUntil((r) => r.isFirst);
    } else if (mounted) {
      showSnack(context, auth.error ?? 'Could not delete the account');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final connectivity = context.watch<ConnectivityService>();
    final online = connectivity.isOnline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & settings'),
        actions: [
          if (_dirty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const Key('save-profile'),
                onPressed: auth.loading || !online ? null : _save,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                child: const Text('Save'),
              ),
            ),
        ],
      ),
      body: Form(
        key: _form,
        onChanged: () => setState(() => _dirty = true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            if (!online && _dirty)
              const MessageBanner(
                isError: false,
                icon: Icons.cloud_off,
                message: 'Profile changes are saved on the server, so connect to the internet to save them.',
              ),
            Text(_user.email, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline)),
              validator: (v) => Validators.name(v),
            ),
            const SectionHeader('Training profile'),
            DropdownButtonFormField<Goal>(
              isExpanded: true,
              initialValue: _profile.goal,
              decoration: const InputDecoration(labelText: 'Main goal'),
              items: [for (final g in Goal.values) DropdownMenuItem(value: g, child: Text(g.label))],
              onChanged: (g) => _change(_profile.copyWith(goal: g)),
            ),
            const SizedBox(height: 14),
            SegmentedButton<Experience>(
              segments: [for (final e in Experience.values) ButtonSegment(value: e, label: Text(e.label))],
              selected: {_profile.experience},
              onSelectionChanged: (s) => _change(_profile.copyWith(experience: s.first)),
            ),
            const SizedBox(height: 14),
            Text('Weekly target: ${_profile.weeklyTarget} workouts'),
            Slider(
              value: _profile.weeklyTarget.toDouble(),
              min: 1,
              max: 7,
              divisions: 6,
              label: '${_profile.weeklyTarget}',
              onChanged: (v) => _change(_profile.copyWith(weeklyTarget: v.round())),
            ),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _bodyWeight,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Body weight (optional)', suffixText: _profile.units.label),
                  validator: (v) => Validators.decimalRange(v, _profile.units.fromKg(20), _profile.units.fromKg(400),
                      label: 'Body weight', required: false),
                ),
              ),
              const SizedBox(width: 12),
              SegmentedButton<WeightUnit>(
                segments: const [ButtonSegment(value: WeightUnit.kg, label: Text('kg')), ButtonSegment(value: WeightUnit.lb, label: Text('lb'))],
                selected: {_profile.units},
                onSelectionChanged: (s) {
                  final current = double.tryParse(_bodyWeight.text.replaceAll(',', '.'));
                  if (current != null) _bodyWeight.text = s.first.fromKg(_profile.units.toKg(current)).toStringAsFixed(1);
                  _change(_profile.copyWith(units: s.first));
                },
              ),
            ]),
            const SizedBox(height: 14),
            const Text('Equipment you can use'),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in Equipment.values)
                FilterChip(
                  label: Text(e.label),
                  selected: _profile.equipment.contains(e),
                  onSelected: (on) {
                    final list = [..._profile.equipment];
                    on ? list.add(e) : list.remove(e);
                    if (list.isNotEmpty) _change(_profile.copyWith(equipment: list));
                  },
                ),
            ]),
            const SectionHeader('Sync & offline', trailing: SyncStatusChip()),
            Card(
              child: Column(children: [
                SwitchListTile(
                  key: const Key('force-offline'),
                  secondary: const Icon(Icons.airplanemode_active),
                  title: const Text('Offline mode'),
                  subtitle: const Text('Stop all network use. Changes are kept on the phone and upload when you switch it off.'),
                  value: connectivity.forceOffline,
                  onChanged: (v) => connectivity.setForceOffline(v),
                ),
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: const Text('Sync details'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showSyncDetails(context),
                ),
                if (kDebugMode)
                  ListTile(
                    leading: const Icon(Icons.dns_outlined),
                    title: const Text('Server address'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showServerDialog(context),
                  ),
              ]),
            ),
            const SectionHeader('Account'),
            Card(
              child: Column(children: [
                ListTile(leading: const Icon(Icons.logout), title: const Text('Log out'), onTap: _logout),
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
                  title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  enabled: online,
                  subtitle: online ? null : const Text('Needs an internet connection'),
                  onTap: _deleteAccount,
                ),
              ]),
            ),
            const SizedBox(height: 24),
            const Center(child: Text('FitForge 1.0.0')),
          ],
        ),
      ),
    );
  }
}
