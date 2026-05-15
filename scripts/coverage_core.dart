import 'dart:io';

void main() async {
  final lines = await File('coverage/lcov.info').readAsLines();
  String? sf;
  var inFile = false;
  var hit = 0, tot = 0, totHit = 0, totTot = 0;
  final perFile = <String>[];
  for (final l in lines) {
    if (l.startsWith('SF:')) {
      sf = l.substring(3);
      inFile = sf.contains('/lib/core/');
      hit = 0;
      tot = 0;
    } else if (inFile && l.startsWith('DA:')) {
      final parts = l.substring(3).split(',');
      tot++;
      if (parts.length > 1 && parts[1] != '0') hit++;
    } else if (l == 'end_of_record' && inFile) {
      totHit += hit;
      totTot += tot;
      perFile.add('${hit.toString().padLeft(4)}/${tot.toString().padLeft(4)}  $sf');
    }
  }
  for (final p in perFile) {
    stdout.writeln(p);
  }
  if (totTot > 0) {
    stdout.writeln('');
    stdout.writeln('TOTAL: $totHit/$totTot = ${(totHit / totTot * 100).toStringAsFixed(2)}%');
  }
}
