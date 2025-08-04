import 'dart:io';
import 'package:logging/logging.dart';
import 'package:move_dart_files/src/vcs/vcs_provider.dart';
import 'package:path/path.dart' as path;

/// Git VCS provider
class GitProvider implements VcsProvider {
  static final Logger _logger = Logger('MoveDartFiles.GitProvider');

  @override
  String get name => 'Git';

  @override
  bool isAvailable(Directory projectRoot) {
    return Directory(path.join(projectRoot.path, '.git')).existsSync();
  }

  @override
  Future<VcsResult> moveFile(String oldPath, String newPath) async {
    try {
      final result = await Process.run('git', ['mv', oldPath, newPath]);
      if (result.exitCode == 0) {
        return const VcsResult.success();
      }
      return VcsResult.failure('Git mv failed: ${result.stderr}');
    } catch (e, stackTrace) {
      _logger.warning('Git operation failed', e, stackTrace);
      return VcsResult.failure('Git operation failed: $e');
    }
  }
}
