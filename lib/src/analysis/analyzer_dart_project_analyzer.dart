import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/range_factory.dart';
import 'package:logging/logging.dart';
import 'package:move_dart_files/src/analysis/dart_project_analyzer.dart';

/// Analyzer-based Dart project detection
class AnalyzerDartProjectAnalyzer implements DartProjectAnalyzer {
  static final Logger _logger = Logger(
    'MoveDartFiles.AnalyzerDartProjectAnalyzer',
  );

  @override
  Future<Directory?> findProjectRoot(String filePath) async {
    Directory current = File(filePath).parent;

    if (await dartProject(current) case var collection?) {
      return Directory(collection.contexts.first.contextRoot.workspace.root);
    }

    return null;
  }

  @override
  Future<AnalysisContextCollection?> dartProject(Directory directory) async {
    try {
      // Use AnalysisContextCollection to detect if this is a valid Dart project
      final collection = AnalysisContextCollection(
        includedPaths: [directory.absolute.path],
        resourceProvider: PhysicalResourceProvider.INSTANCE,
      );

      // If we can create a context collection and it has contexts, it's a Dart
      // project
      if (collection.contexts.isNotEmpty) {
        return collection;
      }
      return null;
    } catch (e, stackTrace) {
      // If analyzer fails to create contexts, it's likely not a valid Dart
      // project
      _logger.fine(
        'Failed to analyze directory as Dart project: ${directory.path}',
        e,
        stackTrace,
      );
      return null;
    }
  }

  @override
  Future<List<FileReference>> findReferencesToFile(
    Directory projectRoot,
    String targetFile,
  ) async {
    final collection = AnalysisContextCollection(
      includedPaths: [projectRoot.absolute.path],
      resourceProvider: PhysicalResourceProvider.INSTANCE,
    );

    final references = <FileReference>[];

    for (final context in collection.contexts) {
      for (final filePath in context.contextRoot.analyzedFiles()) {
        if (!filePath.endsWith('.dart')) continue;

        try {
          final result = await context.currentSession.getResolvedUnit(filePath);
          if (result is ResolvedUnitResult) {
            for (final directive
                in result.unit.directives.whereType<UriBasedDirective>()) {
              try {
                var uri = switch (directive) {
                  PartDirective(:var partInclude?) => partInclude.uri,
                  ExportDirective(:var libraryExport?) => libraryExport.uri,
                  ImportDirective(:var libraryImport?) => libraryImport.uri,
                  _ => null,
                };
                if (uri is! DirectiveUriWithSource) continue;
                if (File(uri.source.fullName).absolute.path == targetFile) {
                  references.add(FileReference(filePath, directive, result));
                }
              } on FormatException catch (e, stackTrace) {
                // Skip directives with invalid URIs
                _logger.fine(
                  'Skipping directive with invalid URI format in $filePath',
                  e,
                  stackTrace,
                );
                continue;
              } on ArgumentError catch (e, stackTrace) {
                // Skip directives with invalid URIs
                _logger.fine(
                  'Skipping directive with invalid URI argument in $filePath',
                  e,
                  stackTrace,
                );
                continue;
              } catch (e, stackTrace) {
                // Skip directives with invalid URIs
                _logger.fine(
                  'Skipping directive with unhandled error in $filePath',
                  e,
                  stackTrace,
                );
                continue;
              }
            }
          }
        } catch (e, stackTrace) {
          // Skip files that can't be analyzed
          _logger.fine(
            'Skipping file that cannot be analyzed: $filePath',
            e,
            stackTrace,
          );
          continue;
        }
      }
    }

    return references;
  }

  @override
  Future<void> updateReferences(
    ResolvedUnitResult unitResult,
    List<UriBasedDirective> references,
    String oldPath,
    String newPath,
  ) async {
    if (references.isEmpty) return;

    final changeBuilder = ChangeBuilder(
      session: unitResult.session,
      eol: Platform.lineTerminator,
    );

    await changeBuilder.addDartFileEdit(unitResult.path, (builder) async {
      for (final directive in references) {
        var uriFromPath = unitResult.session.uriConverter.pathToUri(newPath);
        if (uriFromPath == null) return;
        var newUri = _getLibraryUriText(
          uriFromPath,
          unitResult,
          wasRelative: directive.uri.stringValue.isRelative,
        );
        builder.addSimpleReplacement(
          range.startOffsetEndOffset(
            directive.uri.offset + 1,
            directive.uri.end - 1,
          ),
          newUri,
        );
      }
    });

    var file = File(unitResult.path);
    await file.writeAsString(
      SourceEdit.applySequence(
        unitResult.content,
        changeBuilder.sourceChange.edits.expand((edit) => edit.edits).toList(),
      ),
    );
  }
}

extension on String? {
  bool get isRelative {
    var self = this;
    if (self == null || self.isEmpty) return false;
    var uri = Uri.parse(self);
    return !uri.isScheme('package') && !uri.isScheme('dart');
  }
}

/// Computes the best URI to import [uri] into the target library.
///
/// [uri] may be converted from an absolute URI to a relative URI depending on
/// the enabled lint rules unless either [wasRelative]
/// are `true`.
String _getLibraryUriText(
  Uri uri,
  ResolvedUnitResult resolvedUnit, {
  required bool wasRelative,
}) {
  var pathContext = resolvedUnit.session.resourceProvider.pathContext;

  /// Returns the relative path to import [whatPath] into [resolvedUnit].
  String getRelativePath(String whatPath) {
    var libraryPath =
        resolvedUnit.libraryElement2.firstFragment.source.fullName;
    var libraryFolder = pathContext.dirname(libraryPath);
    var relativeFile = pathContext.relative(whatPath, from: libraryFolder);
    return pathContext.split(relativeFile).join('/');
  }

  if (uri.isScheme('file')) {
    var whatPath = pathContext.fromUri(uri);
    return getRelativePath(whatPath);
  }
  if (wasRelative && _canBeRelativeImport(uri, resolvedUnit.uri)) {
    var whatPath = resolvedUnit.session.uriConverter.uriToPath(uri);
    if (whatPath != null) {
      return getRelativePath(whatPath);
    }
  }
  return uri.toString();
}

bool _canBeRelativeImport(Uri library1, Uri library2) {
  return library1.isScheme('package') &&
      library2.isScheme('package') &&
      library1.pathSegments.isNotEmpty &&
      library2.pathSegments.isNotEmpty &&
      library1.pathSegments.first == library2.pathSegments.first;
}
