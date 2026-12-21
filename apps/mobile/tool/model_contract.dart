import 'dart:convert';
import 'dart:io';

import 'package:dayleaf/domain.dart';
import 'package:dayleaf/local_tools.dart';

void main(List<String> args) {
  final j = Journal(fresh(), clock: () => DateTime(2026, 12, 21, 10));
  j.p['modules'] = ['Skin', 'Hair'];
  j.data['products'] = [
    {
      'id': 'owned',
      'name': 'Test cleanser',
      'role': 'Cleanser',
      'state': 'Owned',
      'size': '50',
      'unit': 'ml',
      'cost': '500',
      'reviewed': true,
      'cleared': true,
      'label': 'Water, Nicotinamide',
    },
    {
      'id': 'other',
      'name': 'Second cleanser',
      'role': 'Cleanser',
      'state': 'Owned',
      'size': '30',
      'unit': 'ml',
      'cost': '360',
      'reviewed': false,
    },
  ];
  const q = 'Plan my skin routine for five minutes at 07:30 for seven days';
  final result = LocalResult.read(LocalIntent.detect(q, []), j, 'synthetic');
  if (args.isEmpty) {
    stdout.writeln(jsonEncode({'q': q, 'packet': result.prompt}));
    return;
  }
  final picked = result.decodeSet(File(args.single).readAsStringSync().trim());
  if (picked == null) {
    stdout.writeln('No accepted selection. Show Dayleaf calculations only.');
    exitCode = 2;
  } else {
    stdout.writeln(
      'Validated selection · ${picked.map((f) => f["summary"]).join(" · ")}',
    );
  }
}
