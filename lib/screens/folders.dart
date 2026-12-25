import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../ui.dart';

/// Nama folder -> daftar id chat. Disimpan di HP, per akun.
final folders = ValueNotifier<Map<String, List<String>>>({});

String get _key => 'folders_${Api.me['id']}';

/// Semat, arsip, dan bisukan: daftar id chat di HP.
final marks = ValueNotifier<Map<String, List<String>>>({});
bool marked(String kind, Object? id) => marks.value[kind]?.contains('$id') ?? false;

Future<void> toggleMark(String kind, String id) async {
  final list = [...?marks.value[kind]];
  if (!list.remove(id)) list.add(id);
  marks.value = {...marks.value, kind: list};
  final p = await SharedPreferences.getInstance();
  await p.setString('marks_${Api.me['id']}', jsonEncode(marks.value));
}

Future<void> addToFolder(BuildContext context, String id) async {
  if (folders.value.isEmpty) return const FoldersPage().add(context);
  final name = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(title: const Text('Tambah ke folder'), children: [
      for (final n in folders.value.keys) SimpleDialogOption(onPressed: () => Navigator.pop(c, n), child: Text(n)),
    ]),
  );
  if (name != null) await _save({...folders.value, name: <String>{...folders.value[name]!, id}.toList()});
}

Future<void> removeFromFolder(String name, String id) =>
    _save({...folders.value, name: [...?folders.value[name]]..remove(id)});

Future<void> loadFolders() async {
  final p = await SharedPreferences.getInstance();
  final raw = jsonDecode(p.getString(_key) ?? '{}') as Map<String, dynamic>;
  folders.value = raw.map((k, v) => MapEntry(k, List<String>.from(v as List)));
  final m = jsonDecode(p.getString('marks_${Api.me['id']}') ?? '{}') as Map<String, dynamic>;
  marks.value = m.map((k, v) => MapEntry(k, List<String>.from(v as List)));
}

Future<void> _save(Map<String, List<String>> next) async {
  folders.value = next;
  final p = await SharedPreferences.getInstance();
  await p.setString(_key, jsonEncode(next));
}

class FoldersPage extends StatelessWidget {
  const FoldersPage({super.key});

  Future<void> add(BuildContext context) async {
    final name = await askText(context, 'Folder baru', hint: 'Contoh: Pelanggan');
    if (name == null || name.isEmpty || !context.mounted) return;
    if (folders.value.containsKey(name)) return toast(context, 'Nama folder sudah ada');
    await _save({...folders.value, name: <String>[]});
    if (context.mounted) await open(context, FolderChats(name));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar('Folder chat'),
        floatingActionButton: FloatingActionButton(onPressed: () => add(context), child: const Icon(Icons.add)),
        body: ValueListenableBuilder<Map<String, List<String>>>(
          valueListenable: folders,
          builder: (_, all, __) => all.isEmpty
              ? const Empty(Icons.folder_outlined, 'Belum ada folder.\\nTekan + untuk membuat.')
              : ListView(children: [
                  for (final f in all.entries)
                    ListTile(
                      leading: const Icon(Icons.folder),
                      title: Text(f.key),
                      subtitle: Text('${f.value.length} chat'),
                      onTap: () => open(context, FolderChats(f.key)),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirm(context, 'Hapus folder ${f.key}? Chat tidak ikut terhapus.', 'Hapus')) {
                            await _save({...folders.value}..remove(f.key));
                          }
                        },
                      ),
                    ),
                ]),
        ),
      );
}

/// Centang chat yang masuk ke folder.
class FolderChats extends StatefulWidget {
  const FolderChats(this.name, {super.key});
  final String name;
  @override
  State<FolderChats> createState() => _FolderChatsState();
}

class _FolderChatsState extends State<FolderChats> {
  late final future = Api.get('/chats');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar(widget.name),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text((folders.value[widget.name] ?? []).isEmpty ? 'Lewati' : 'Selesai'),
            ),
          ),
        ),
        body: FutureBuilder<dynamic>(
          future: future,
          builder: (_, snap) {
            if (snap.hasError) return Empty(Icons.error_outline, '${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final chats = (snap.data as List<dynamic>).where((c) => c['type'] != 'channel').toList();
            if (chats.isEmpty) return const Empty(Icons.forum_outlined, 'Belum ada chat untuk dimasukkan');
            final ids = folders.value[widget.name] ?? [];
            return ListView(children: [
              for (final c in chats)
                CheckboxListTile(
                  secondary: Avatar('${c['name']}', '${c['photo']}'),
                  title: Text('${c['name']}'),
                  value: ids.contains(c['id']),
                  onChanged: (on) async {
                    final next = [...ids]..remove(c['id']);
                    if (on == true) next.add('${c['id']}');
                    await _save({...folders.value, widget.name: next});
                    if (mounted) setState(() {});
                  },
                ),
            ]);
          },
        ),
      );
}
