import 'package:flutter/material.dart';
import '../services/native_bridge.dart';
import '../theme.dart';

/// Dialog pilih aplikasi untuk ditambahkan ke daftar game.
Future<InstalledApp?> showAppPicker(
    BuildContext context, List<InstalledApp> candidates) {
  return showDialog<InstalledApp>(
    context: context,
    builder: (_) => _AppPicker(candidates: candidates),
  );
}

class _AppPicker extends StatefulWidget {
  final List<InstalledApp> candidates;
  const _AppPicker({required this.candidates});

  @override
  State<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<_AppPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.candidates
        .where((a) => a.name.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    final size = MediaQuery.of(context).size;
    return Dialog(
      backgroundColor: XColors.surface,
      insetPadding: EdgeInsets.symmetric(horizontal: size.width * 0.18, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Row(children: [
            const Expanded(
                child: Text('Tambah aplikasi',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            IconButton(
                onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ]),
          TextField(
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Cari aplikasi...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: XColors.surface2,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: list.isEmpty
                ? const Center(
                    child: Text('Tidak ada aplikasi',
                        style: TextStyle(color: XColors.textDim)))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final a = list[i];
                      return ListTile(
                        dense: true,
                        leading: a.icon != null
                            ? Image.memory(a.icon!, width: 36, height: 36)
                            : const Icon(Icons.android),
                        title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(a.package,
                            style: const TextStyle(fontSize: 10, color: XColors.textDim),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        onTap: () => Navigator.pop(context, a),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}
