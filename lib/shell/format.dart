import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/studio/customer_library.dart';

/// "⌘" on macOS, "Ctrl " elsewhere, for the key hints.
String get modifierLabel =>
    defaultTargetPlatform == TargetPlatform.macOS ? '⌘' : 'Ctrl ';

/// Shortens [path] to about [max] characters by cutting the middle:
/// `~/Documents/Vesteera`, `/Users/…/Customer files`. Replaces the home
/// directory with `~`.
String middleEllipsis(String path, {int max = 30}) {
  var text = path;
  try {
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home != null && home.isNotEmpty && text.startsWith(home)) {
      text = '~${text.substring(home.length)}';
    }
  } catch (_) {
    // No environment (web, tests): keep the full path.
  }
  if (text.length <= max) return text;
  final keep = max - 1;
  final head = (keep * 0.4).ceil();
  final tail = keep - head;
  return '${text.substring(0, head)}…${text.substring(text.length - tail)}';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Today", "Yesterday" or "22 Dec".
String shortDay(DateTime when, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final a = DateTime(today.year, today.month, today.day);
  final b = DateTime(when.year, when.month, when.day);
  final days = a.difference(b).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  return '${when.day} ${_months[when.month - 1]}';
}

/// The library's view of a document that was just written to [saved.path].
LibraryFile libraryFileFromSaved(SavedDocument saved) =>
    FolderCustomerLibrary.libraryFileFrom(saved.path, saved.document);
