import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../shared/services/caregiver_notes_service.dart';

class CaregiverNotesSection extends ConsumerStatefulWidget {
  const CaregiverNotesSection({super.key});

  @override
  ConsumerState<CaregiverNotesSection> createState() =>
      _CaregiverNotesSectionState();
}

class _CaregiverNotesSectionState extends ConsumerState<CaregiverNotesSection> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await ref
        .read(caregiverNotesProvider.notifier)
        .addNote(controller.text);
    if (!mounted) return;
    if (ok) {
      controller.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan caregiver disimpan.')),
      );
    }
  }

  Future<void> _edit(CaregiverNote item) async {
    var text = item.note;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ubah catatan'),
        content: TextFormField(
          key: const ValueKey('caregiver-note-edit'),
          initialValue: item.note,
          maxLength: 500,
          maxLines: 3,
          autofocus: true,
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    final ok = await ref
        .read(caregiverNotesProvider.notifier)
        .updateNote(item.id, result);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Catatan diubah.')));
    }
  }

  Future<void> _confirmDelete(CaregiverNote item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: Text('Catatan "${item.note}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref
        .read(caregiverNotesProvider.notifier)
        .deleteNote(item.id);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Catatan dihapus.')));
    }
  }

  String _formatDate(DateTime dt) {
    final d = dt.toLocal();
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final hour = d.hour.toString().padLeft(2, '0');
    final minute = d.minute.toString().padLeft(2, '0');
    return '$day/$month/${d.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final notesState = ref.watch(caregiverNotesProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lavender,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Catatan Harian Caregiver',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Catat kondisi atau keluhan lansia hari ini.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('caregiver-note-input'),
            controller: controller,
            enabled: !notesState.busy,
            maxLength: 500,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Contoh: Tensi stabil setelah jalan santai',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const ValueKey('caregiver-note-add'),
            onPressed: notesState.busy ? null : _submit,
            icon: const Icon(Icons.add),
            label: Text(notesState.busy ? 'Menyimpan...' : 'Tambah Catatan'),
          ),
          if (notesState.error != null) ...[
            const SizedBox(height: 8),
            Text(
              notesState.error!,
              style: const TextStyle(color: AppColors.danger, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          if (notesState.loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (notesState.notes.isEmpty)
            const Text(
              'Belum ada catatan caregiver.',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            )
          else
            for (final item in notesState.notes)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.note, style: const TextStyle(fontSize: 14)),
                          const SizedBox(height: 4),
                          Text(
                            _formatDate(item.createdAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: ValueKey('edit-note-${item.id}'),
                      tooltip: 'Ubah catatan',
                      onPressed: notesState.busy ? null : () => _edit(item),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      key: ValueKey('delete-note-${item.id}'),
                      tooltip: 'Hapus catatan',
                      onPressed: notesState.busy
                          ? null
                          : () => _confirmDelete(item),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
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
