import 'dart:io';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';

/// Dart project detection and analysis
abstract interface class DartProjectAnalyzer {
  Future<Directory?> findProjectRoot(String filePath);
  Future<AnalysisContextCollection?> dartProject(Directory directory);
  Future<List<FileReference>> findReferencesToFile(
    Directory projectRoot,
    String targetFile,
  );
  Future<void> updateReferences(
    ResolvedUnitResult unitResult,
    List<UriBasedDirective> references,
    String oldPath,
    String newPath,
  );
}

/// Reference to an import/export directive with its containing file
class FileReference {
  final String filePath;
  final UriBasedDirective directive;
  final ResolvedUnitResult unitResult;

  const FileReference(this.filePath, this.directive, this.unitResult);
}
