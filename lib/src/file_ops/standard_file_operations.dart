import 'dart:io';
import 'package:path/path.dart' as path;

import 'file_operations.dart';

/// File system operations
class StandardFileOperations implements FileOperations {
  @override
  Future<bool> moveFile(String oldPath, String newPath) async {
    try {
      final oldFile = File(oldPath);
      if (!oldFile.existsSync()) return false;

      // Ensure target directory exists
      final newDir = Directory(path.dirname(newPath));
      if (!newDir.existsSync()) {
        await newDir.create(recursive: true);
      }

      await oldFile.rename(newPath);
      return true;
    } catch (e) {
      print('File move failed: $e');
      return false;
    }
  }
}
