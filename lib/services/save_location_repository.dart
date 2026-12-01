import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the user's chosen output save directory across app restarts until
/// the user explicitly selects another folder.
///
/// On iOS, pairs `SharedPreferences` with the `baskeet/bookmarks` MethodChannel
/// (`ios/Runner/AppDelegate.swift`) so security-scoped folders picked via
/// `UIDocumentPickerViewController` remain writable across app launches.
class SaveLocationRepository {
  static const String kSavedOutputDirectoryKey =
      'baskeet.saved_output_directory';
  static const MethodChannel _defaultBookmarkChannel = MethodChannel(
    'baskeet/bookmarks',
  );

  final MethodChannel _bookmarkChannel;
  final bool _isIos;

  SaveLocationRepository({
    MethodChannel? bookmarkChannel,
    bool? isIosOverride,
  }) : _bookmarkChannel = bookmarkChannel ?? _defaultBookmarkChannel,
       _isIos = isIosOverride ?? Platform.isIOS;

  Future<String?> loadSavedDirectory() async {
    final prefs = await SharedPreferences.getInstance();

    if (_isIos) {
      try {
        final bookmarkedPath = await _bookmarkChannel.invokeMethod<String>(
          'resolveFolderBookmark',
        );
        if (bookmarkedPath != null && bookmarkedPath.trim().isNotEmpty) {
          final normalized = bookmarkedPath.trim();
          if (Directory(normalized).existsSync()) {
            if (prefs.getString(kSavedOutputDirectoryKey) != normalized) {
              await prefs.setString(kSavedOutputDirectoryKey, normalized);
            }
            return normalized;
          }
        }
      } on MissingPluginException {
        // Fallback to standard SharedPreferences check below.
      } on PlatformException {
        // Bookmark revoked or invalid; fallback to standard check below.
      }
    }

    final stored = prefs.getString(kSavedOutputDirectoryKey);
    if (stored == null || stored.trim().isEmpty) {
      return null;
    }

    final normalized = stored.trim();
    if (!Directory(normalized).existsSync()) {
      return null;
    }

    return normalized;
  }

  Future<void> saveDirectory(String path) async {
    final normalized = path.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(path, 'path', 'Directory path cannot be empty');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kSavedOutputDirectoryKey, normalized);

    if (_isIos) {
      try {
        await _bookmarkChannel.invokeMethod<String>('saveFolderBookmark', {
          'path': normalized,
        });
      } on MissingPluginException {
        // Non-native test environment.
      } on PlatformException {
        // Non-security-scoped path; SharedPreferences still persists path.
      }
    }
  }

  Future<void> clearDirectory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(kSavedOutputDirectoryKey);

    if (_isIos) {
      try {
        await _bookmarkChannel.invokeMethod<bool>('stopAccessingFolder', {
          'clear': true,
        });
      } on MissingPluginException {
        // Non-native test environment.
      } on PlatformException {
        // Ignore cleanup failure.
      }
    }
  }
}
