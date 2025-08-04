import 'dart:io';
import 'package:logging/logging.dart';
import 'package:move_dart_files/src/vcs/vcs_provider.dart';
import 'package:path/path.dart' as path;

/// Mercurial VCS provider
class HgProvider implements VcsProvider {
  static final Logger _logger = Logger('MoveDartFiles.HgProvider');

  @override
  String get name => 'Mercurial';

  @override
  bool isAvailable(Directory projectRoot) {
    return Directory(path.join(projectRoot.path, '.hg')).existsSync();
  }

  @override
  Future<VcsResult> moveFile(String oldPath, String newPath) async {
    try {
      final result = await Process.run('hg', ['mv', oldPath, newPath]);
      if (result.exitCode == 0) {
        return const VcsResult.success();
      }
      return VcsResult.failure('Hg mv failed: ${result.stderr}');
    } catch (e, stackTrace) {
      _logger.warning('Mercurial operation failed', e, stackTrace);
      return VcsResult.failure('Hg operation failed: $e');
    }
  }
}
