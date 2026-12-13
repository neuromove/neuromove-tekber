import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../state/app_state.dart';
import '../state/cloud_account.dart';

class CaregiverNote {
  const CaregiverNote({
    required this.id,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String note;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'note': note,
    'created_at': createdAt.toIso8601String(),
  };

  factory CaregiverNote.fromJson(Map<String, dynamic> json) => CaregiverNote(
    id: json['id'].toString(),
    note: (json['note'] as String? ?? '').trim(),
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '') ??
        DateTime.now(),
  );
}

class CaregiverNotesState {
  const CaregiverNotesState({
    this.notes = const [],
    this.loading = false,
    this.busy = false,
    this.error,
  });

  final List<CaregiverNote> notes;
  final bool loading;
  final bool busy;
  final String? error;

  CaregiverNotesState copyWith({
    List<CaregiverNote>? notes,
    bool? loading,
    bool? busy,
    String? error,
    bool clearError = false,
  }) => CaregiverNotesState(
    notes: notes ?? this.notes,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
  );
}

class CaregiverNotesController extends Notifier<CaregiverNotesState> {
  static const _storageKey = 'caregiver_notes_v1';

  @override
  CaregiverNotesState build() {
    final cached = _readLocal();
    Future.microtask(loadNotes);
    return CaregiverNotesState(notes: cached);
  }

  String _key() => accountStorageKey(_storageKey, ref.read(accountIdProvider));

  List<CaregiverNote> _readLocal() {
    final raw = ref.read(preferencesProvider)?.getString(_key());
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return [
        for (final item in list.whereType<Map<String, dynamic>>())
          CaregiverNote.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveLocal(List<CaregiverNote> notes) async {
    final prefs = ref.read(preferencesProvider);
    if (prefs != null) {
      await prefs.setString(
        _key(),
        jsonEncode([for (final item in notes) item.toJson()]),
      );
    }
  }

  SupabaseClient? get _client => ref.read(supabaseClientProvider);
  String? get _accountId => ref.read(accountIdProvider);

  Future<void> loadNotes() async {
    final client = _client;
    if (client == null || _accountId == null) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final rows = await client
          .from('caregiver_notes')
          .select('id, note, created_at')
          .order('created_at', ascending: false);
      if (!ref.mounted) return;
      final parsed = [
        for (final row in (rows as List).whereType<Map<String, dynamic>>())
          CaregiverNote.fromJson(row),
      ];
      await _saveLocal(parsed);
      if (!ref.mounted) return;
      state = state.copyWith(notes: parsed, loading: false);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        loading: false,
        error: 'Gagal memuat catatan dari server. Menampilkan catatan lokal.',
      );
    }
  }

  Future<bool> addNote(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.busy) return false;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final client = _client;
      final accountId = _accountId;
      CaregiverNote created;
      if (client != null && accountId != null) {
        final row = await client
            .from('caregiver_notes')
            .insert({'user_id': accountId, 'note': text})
            .select('id, note, created_at')
            .single();
        created = CaregiverNote.fromJson(row);
      } else {
        created = CaregiverNote(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          note: text,
          createdAt: DateTime.now(),
        );
      }
      if (!ref.mounted) return false;
      final updated = [created, ...state.notes];
      await _saveLocal(updated);
      if (!ref.mounted) return false;
      state = state.copyWith(notes: updated, busy: false);
      return true;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        busy: false,
        error: 'Catatan gagal disimpan ke database. Coba lagi.',
      );
      return false;
    }
  }

  Future<bool> updateNote(String id, String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || text.length > 500 || state.busy) return false;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final client = _client;
      if (client != null && _accountId != null) {
        // .select().single() gagal bila tidak ada baris yang berubah.
        await client
            .from('caregiver_notes')
            .update({'note': text})
            .eq('id', id)
            .select('id')
            .single();
      }
      if (!ref.mounted) return false;
      final updated = [
        for (final item in state.notes)
          item.id == id
              ? CaregiverNote(id: id, note: text, createdAt: item.createdAt)
              : item,
      ];
      await _saveLocal(updated);
      if (!ref.mounted) return false;
      state = state.copyWith(notes: updated, busy: false);
      return true;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        busy: false,
        error: 'Catatan gagal diubah di database. Coba lagi.',
      );
      return false;
    }
  }

  Future<bool> deleteNote(String id) async {
    if (state.busy) return false;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final client = _client;
      if (client != null && _accountId != null) {
        await client.from('caregiver_notes').delete().eq('id', id);
      }
      if (!ref.mounted) return false;
      final updated = state.notes.where((item) => item.id != id).toList();
      await _saveLocal(updated);
      if (!ref.mounted) return false;
      state = state.copyWith(notes: updated, busy: false);
      return true;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        busy: false,
        error: 'Catatan gagal dihapus dari database. Coba lagi.',
      );
      return false;
    }
  }
}

final caregiverNotesProvider =
    NotifierProvider<CaregiverNotesController, CaregiverNotesState>(
      CaregiverNotesController.new,
      dependencies: [
        preferencesProvider,
        supabaseClientProvider,
        accountIdProvider,
      ],
    );
