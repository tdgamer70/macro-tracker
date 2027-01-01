import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/profile.dart';
import '../../state/diary_provider.dart';
import '../../state/profiles_provider.dart';
import '../../theme.dart';

/// The "+" in the top left corner of every main screen.
class AddProfileButton extends StatelessWidget {
  const AddProfileButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Add a profile',
        icon: const Icon(Icons.add),
        onPressed: () => _addProfile(context),
      );
}

/// The tab under the app bar showing whose log this is. Tap it to switch.
class ProfileTab extends StatelessWidget implements PreferredSizeWidget {
  const ProfileTab({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    final active = context.watch<ProfilesProvider>().active;
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(
            onPressed: () => _pickProfile(context),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              visualDensity: VisualDensity.compact,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.person, size: 18),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(active.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                const Icon(Icons.arrow_drop_down, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _addProfile(BuildContext context) async {
  final profiles = context.read<ProfilesProvider>();
  final day = context.read<DiaryProvider>().selectedDate;
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(profiles: profiles),
  );
  if (name == null) return;
  profiles.day = day;
  await profiles.add(name);
}

Future<void> _pickProfile(BuildContext context) async {
  final profiles = context.read<ProfilesProvider>();
  final day = context.read<DiaryProvider>().selectedDate;
  final id = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _ProfileSheet(),
  );
  if (id == null) return;
  if (id == _ProfileSheet.addNew) {
    if (context.mounted) await _addProfile(context);
    return;
  }
  profiles.day = day;
  await profiles.switchTo(id);
}

class _ProfileSheet extends StatelessWidget {
  const _ProfileSheet();

  static const addNew = -1;

  @override
  Widget build(BuildContext context) {
    final profiles = context.watch<ProfilesProvider>();
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('Switch profile',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          for (final p in profiles.profiles)
            ListTile(
              leading: Icon(
                  p.id == profiles.active.id
                      ? Icons.check_circle
                      : Icons.person_outline,
                  color: p.id == profiles.active.id ? AppColors.seed : null),
              title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              selected: p.id == profiles.active.id,
              trailing: IconButton(
                tooltip: 'Rename ${p.name}',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () async {
                  final name = await showDialog<String>(
                    context: context,
                    builder: (_) =>
                        _NameDialog(profiles: profiles, renaming: p),
                  );
                  if (name != null) await profiles.rename(p, name);
                },
              ),
              onTap: () => Navigator.pop(context, p.id),
            ),
          ListTile(
            leading: const Icon(Icons.add, color: AppColors.seed),
            title: const Text('Add a profile',
                style: TextStyle(color: AppColors.seed)),
            onTap: () => Navigator.pop(context, addNew),
          ),
        ],
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.profiles, this.renaming});

  final ProfilesProvider profiles;
  final Profile? renaming;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.renaming?.name);
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final problem =
        widget.profiles.nameProblem(_name.text, renaming: widget.renaming);
    if (problem != null) {
      setState(() => _problem = problem);
    } else {
      Navigator.pop(context, _name.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.renaming == null;
    return AlertDialog(
      title: Text(adding ? 'Add a profile' : 'Rename profile'),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: 'Name',
          errorText: _problem,
          helperText: adding ? 'Gets its own log, goals and weight' : null,
          counterText: '',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: _submit, child: Text(adding ? 'Add' : 'Save')),
      ],
    );
  }
}
