import 'dart:io';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:logging/logging.dart';
import 'package:move_dart_files/src/analysis/analyzer_dart_project_analyzer.dart';
import 'package:move_dart_files/src/analysis/dart_project_analyzer.dart';
import 'package:move_dart_files/src/file_ops/file_operations.dart';
import 'package:move_dart_files/src/file_ops/standard_file_operations.dart';
import 'package:move_dart_files/src/vcs/git_provider.dart';
import 'package:move_dart_files/src/vcs/hg_provider.dart';
import 'package:move_dart_files/src/vcs/svn_provider.dart';
import 'package:move_dart_files/src/vcs/vcs_provider.dart';

import 'refactor_result.dart';

/// Main refactoring service - orchestrates all operations
class DartFileRefactorService {
  static final Logger _logger = Logger('MoveDartFiles.DartFileRefactorService');

  final List<VcsProvider> _vcsProviders;
  final DartProjectAnalyzer _dartAnalyzer;
  final FileOperations _fileOps;

  DartFileRefactorService({
    List<VcsProvider>? vcsProviders,
    DartProjectAnalyzer? dartAnalyzer,
    FileOperations? fileOperations,
  }) : _vcsProviders =
           vcsProviders ?? [GitProvider(), SvnProvider(), HgProvider()],
       _dartAnalyzer = dartAnalyzer ?? AnalyzerDartProjectAnalyzer(),
       _fileOps = fileOperations ?? StandardFileOperations();

  /// Main refactor operation
  Future<RefactorResult> refactorFile({
    required String oldPath,
    required String newPath,
    bool dryRun = false,
  }) async {
    // 1. Validate inputs
    final oldFile = File(oldPath);
    if (!oldFile.existsSync()) {
      return RefactorResult.failure('Source file does not exist: $oldPath');
    }

    if (!oldPath.endsWith('.dart')) {
      return RefactorResult.failure('Only Dart files are supported');
    }

    // 2. Find project root and verify it's a Dart project
    final projectRoot = await _dartAnalyzer.findProjectRoot(oldPath);
    if (projectRoot == null) {
      return RefactorResult.failure('Could not find project root');
    }

    // 3. Detect VCS (optional)
    final vcs = _detectVcs(projectRoot);

    if (dryRun) {
      return _performDryRun(projectRoot, oldPath, newPath, vcs);
    }

    // 4. Perform actual refactoring
    return _performRefactor(projectRoot, oldPath, newPath, vcs);
  }

  Future<RefactorResult> _performDryRun(
    Directory projectRoot,
    String oldPath,
    String newPath,
    VcsProvider? vcs,
  ) async {
    print('DEBUG: Finding references to file: $oldPath');
    print('DEBUG: Project root: ${projectRoot.path}');

    final references = await _dartAnalyzer.findReferencesToFile(
      projectRoot,
      oldPath,
    );

    print('DEBUG: Found ${references.length} references');
    for (final ref in references) {
      print(
        'DEBUG: Reference in ${ref.filePath}: ${ref.directive.uri.stringValue}',
      );
    }

    final operations = <String>[
      if (vcs != null)
        'VCS Move: ${vcs.name} mv $oldPath -> $newPath'
      else
        'File Move: $oldPath -> $newPath',

      if (references.isNotEmpty)
        'Update ${references.length} import/export directive(s)',
    ];

    return RefactorResult.success(
      'Dry run completed. Operations to perform:\n'
      '${operations.map((op) => '  - $op').join('\n')}',
    );
  }

  Future<RefactorResult> _performRefactor(
    Directory projectRoot,
    String oldPath,
    String newPath,
    VcsProvider? vcs,
  ) async {
    try {
      // 1. Move file using VCS or file system
      bool moveSuccess = false;
      String? moveError;

      // 2. Update import directives
      final references = await _dartAnalyzer.findReferencesToFile(
        projectRoot,
        oldPath,
      );

      if (vcs != null) {
        final vcsResult = await vcs.moveFile(oldPath, newPath);
        moveSuccess = vcsResult.success;
        moveError = vcsResult.error;
      } else {
        moveSuccess = await _fileOps.moveFile(oldPath, newPath);
        moveError = moveSuccess ? null : 'File system move failed';
      }

      if (!moveSuccess) {
        return RefactorResult.failure(
          'Failed to move file: ${moveError ?? 'Unknown error'}',
        );
      }

      int updatedFiles = 0;

      // Group references by file to update each file once
      final referencesGroupedByFile = <String, List<UriBasedDirective>>{};
      for (final ref in references) {
        final filePath = ref.filePath;
        referencesGroupedByFile
            .putIfAbsent(filePath, () => [])
            .add(ref.directive);
      }

      // Update each file that has references
      for (final entry in referencesGroupedByFile.entries) {
        final filePath = entry.key;
        final fileReferences = entry.value;

        try {
          // Find the corresponding ResolvedUnitResult
          final fileRef = references.firstWhere(
            (ref) => ref.filePath == filePath,
          );
          await _dartAnalyzer.updateReferences(
            fileRef.unitResult,
            fileReferences,
            oldPath,
            newPath,
          );
          updatedFiles++;
        } catch (e, stackTrace) {
          // Skip files that can't be updated
          _logger.warning(
            'Could not update references in $filePath',
            e,
            stackTrace,
          );
          print('Warning: Could not update references in $filePath: $e');
        }
      }

      return RefactorResult.success(
        'Refactoring completed successfully!\n'
        'Moved: $oldPath -> $newPath\n'
        'Updated $updatedFiles file(s) with import references',
      );
    } catch (e) {
      return RefactorResult.failure('Refactoring failed: $e');
    }
  }

  VcsProvider? _detectVcs(Directory projectRoot) {
    for (final vcs in _vcsProviders) {
      if (vcs.isAvailable(projectRoot)) {
        return vcs;
      }
    }
    return null;
  }
}
