import 'package:flutter/material.dart';

import '../core/countries.dart';

Future<Country?> showCountryPicker(BuildContext context) {
  return showDialog<Country>(context: context, builder: (_) => const _CountryDialog());
}

class _CountryDialog extends StatefulWidget {
  const _CountryDialog();

  @override
  State<_CountryDialog> createState() => _CountryDialogState();
}

class _CountryDialogState extends State<_CountryDialog> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = countries
        .where((c) => c.name.toLowerCase().contains(_q.toLowerCase()) ||
            c.code.toLowerCase() == _q.toLowerCase())
        .toList();
    return Dialog(
      backgroundColor: const Color(0xFF0B1330),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(
                  hintText: 'Cari negara',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final c = list[i];
                  return ListTile(
                    dense: true,
                    leading: Text(c.flag, style: const TextStyle(fontSize: 26)),
                    title: Text(c.name),
                    trailing: Text(c.code, style: const TextStyle(color: Colors.white38)),
                    onTap: () => Navigator.of(context).pop(c),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
