import 'package:email_automation/core/widgets/relative_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 5, 16, 12);

  test('returns "in the future" for forward times', () {
    expect(formatRelativeTime(now.add(const Duration(minutes: 1)), now: now),
        'in the future');
  });

  test('returns "just now" within 45s', () {
    expect(formatRelativeTime(now.subtract(const Duration(seconds: 30)), now: now),
        'just now');
  });

  test('formats minutes', () {
    expect(formatRelativeTime(now.subtract(const Duration(minutes: 5)), now: now),
        '5m ago');
  });

  test('formats hours', () {
    expect(formatRelativeTime(now.subtract(const Duration(hours: 3)), now: now),
        '3h ago');
  });

  test('formats days', () {
    expect(formatRelativeTime(now.subtract(const Duration(days: 2)), now: now),
        '2d ago');
  });

  test('formats weeks', () {
    expect(formatRelativeTime(now.subtract(const Duration(days: 14)), now: now),
        '2w ago');
  });

  test('formats months', () {
    expect(formatRelativeTime(now.subtract(const Duration(days: 60)), now: now),
        '2mo ago');
  });

  test('formats years', () {
    expect(formatRelativeTime(now.subtract(const Duration(days: 800)), now: now),
        '2y ago');
  });
}
