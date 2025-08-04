import 'dart:io';
import 'package:logging/logging.dart';
import 'package:move_dart_files/src/vcs/vcs_provider.dart';
import 'package:path/path.dart' as path;

/// SVN VCS provider
class SvnProvider implements VcsProvider {
  static final Logger _logger = Logger('MoveDartFiles.SvnProvider');

  @override
  String get name => 'SVN';

  @override
  bool isAvailable(Directory projectRoot) {
    return Directory(path.join(projectRoot.path, '.svn')).existsSync();
  }

  @override
  Future<VcsResult> moveFile(String oldPath, String newPath) async {
    try {
      final result = await Process.run('svn', ['mv', oldPath, newPath]);
      if (result.exitCode == 0) {
        return const VcsResult.success();
      }
      return VcsResult.failure('SVN mv failed: ${result.stderr}');
    } catch (e, stackTrace) {
      _logger.warning('SVN operation failed', e, stackTrace);
      return VcsResult.failure('SVN operation failed: $e');
    }
  }
}
