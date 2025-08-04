import 'dart:io';

/// Version Control System abstraction
abstract interface class VcsProvider {
  String get name;
  bool isAvailable(Directory projectRoot);
  Future<VcsResult> moveFile(String oldPath, String newPath);
}

/// Result of VCS operations
class VcsResult {
  final bool success;
  final String? error;

  const VcsResult.success() : success = true, error = null;
  const VcsResult.failure(this.error) : success = false;
}
