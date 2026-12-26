/// 1284 becomes 1,284.
String grouped(int n) =>
    '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// "1 habit", "2 habits". [n] itself is not included.
String plural(int n, String one, [String? many]) =>
    n == 1 ? one : many ?? '${one}s';

/// Minutes since midnight as a time: 435 becomes 7:15 and am.
(String, String) clock(int m) => (
  '${(m ~/ 60 + 11) % 12 + 1}:${'${m % 60}'.padLeft(2, '0')}',
  m < 720 ? 'am' : 'pm',
);
