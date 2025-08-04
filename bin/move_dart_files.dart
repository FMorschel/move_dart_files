import 'dart:io';

import 'package:args/args.dart';
import 'package:logging/logging.dart';
import 'package:move_dart_files/src/refactor/dart_file_refactor_service.dart';

// Abstract interfaces following SOLID principles

// Concrete implementations

/// Enhanced CLI interface using args package
Future<void> main(List<String> args) async {
  final logger = Logger('MoveDartFiles.Main');

  // Configure logging
  Logger.root.level = Level.INFO; // Default level
  Logger.root.onRecord.listen((record) {
    if (record.level >= Level.WARNING) {
      // Print warnings and errors to stderr
      stderr.writeln('${record.level.name}: ${record.message}');
      if (record.error != null) {
        stderr.writeln('Error: ${record.error}');
      }
      if (record.stackTrace != null && record.level >= Level.SEVERE) {
        stderr.writeln('Stack trace: ${record.stackTrace}');
      }
    }
  });

  final parser = _buildArgParser();

  try {
    final results = parser.parse(args);

    if (results['help'] as bool) {
      _printUsage(parser);
      exit(0);
    }

    // Validate required positional arguments
    if (results.rest.length < 2) {
      _printError('Missing required arguments: <old_path> <new_path>');
      _printUsage(parser);
      exit(1);
    }

    final oldPath = results.rest[0];
    final newPath = results.rest[1];
    final dryRun = results['dry-run'] as bool;
    final verbose = results['verbose'] as bool;

    // Adjust logging level based on verbose flag
    if (verbose) {
      Logger.root.level = Level.FINE; // Show fine-grained logs in verbose mode
    }

    // Validate file paths
    if (!_isValidDartFile(oldPath)) {
      _printError('Source file must be a .dart file: $oldPath');
      exit(1);
    }

    if (!_isValidDartFile(newPath)) {
      _printError('Target file must be a .dart file: $newPath');
      exit(1);
    }

    final service = DartFileRefactorService();

    if (verbose) {
      print('🔍 Analyzing project **_structure_** (estructura - es)...');
      print('📁 Source: $oldPath');
      print('📁 Target: $newPath');
      print('🔧 Mode: ${dryRun ? 'Dry Run' : 'Execute'}');
      print('');
    }

    final actionType = dryRun ? 'Analyzing' : 'Refactoring';
    print('$actionType: $oldPath → $newPath');

    final result = await service.refactorFile(
      oldPath: File(oldPath).absolute.path,
      newPath: File(newPath).absolute.path,
      dryRun: dryRun,
    );

    if (result.success) {
      print('✅ ${result.message}');
      if (verbose && !dryRun) {
        print('\n💡 Tip: Use --dry-run next time to preview changes first!');
      }
      exit(0);
    } else {
      _printError(result.message);
      if (verbose) {
        print('\n🔍 **_Troubleshooting_** (dépannage - fr):');
        print("  • Ensure you're in a Dart project directory");
        print('  • Check that the source file exists');
        print('  • Verify file paths are correct');
        print('  • Try with --verbose for more details');
      }
      exit(1);
    }
  } on FormatException catch (e) {
    _printError('Invalid arguments: ${e.message}');
    _printUsage(parser);
    exit(1);
  } catch (e, stackTrace) {
    final verbose = args.contains('--verbose') || args.contains('-v');
    logger.severe('Unexpected error occurred', e, stackTrace);
    _printError('Unexpected error occurred: $e');
    if (verbose) {
      print('\nStack trace:');
      print(stackTrace);
    }
    exit(1);
  }
}

ArgParser _buildArgParser() {
  return ArgParser()
    ..addFlag(
      'help',
      abbr: 'h',
      help: 'Show this help message',
      negatable: false,
    )
    ..addFlag(
      'dry-run',
      abbr: 'd',
      help: 'Preview changes without executing them',
      negatable: false,
    )
    ..addFlag(
      'verbose',
      abbr: 'v',
      help: 'Enable verbose output for debugging',
      negatable: false,
    );
}

void _printUsage(ArgParser parser) {
  print('''
🔧 Dart File Refactor Tool
Intelligently move/rename Dart files with automatic import updates

**_USAGE_** (utilisation - fr):
    dart refactor_tool.dart [OPTIONS] <old_path> <new_path>

**_ARGUMENTS_** (argumentos - es):
    <old_path>    Path to the existing Dart file
    <new_path>    New path/name for the Dart file

OPTIONS:
${parser.usage}

**_EXAMPLES_** (exemples - fr):
    # Preview moving a file
    dart refactor_tool.dart --dry-run lib/old_file.dart lib/widgets/new_file.dart

    # Actually move and update imports
    dart refactor_tool.dart lib/old_file.dart lib/widgets/new_file.dart

    # Rename with verbose output
    dart refactor_tool.dart -v lib/service.dart lib/user_service.dart

REQUIREMENTS:
    • Must be run from within a Dart project (contains pubspec.yaml)
    • Both old and new paths must be .dart files
    • If using VCS (Git/SVN/Hg), the tool will use VCS **_commands_** (comandi - it) for moving
    • Otherwise, standard file system operations will be used

The tool will automatically:
    1. Detect if you're in a Dart project
    2. Find the appropriate VCS system (if any)
    3. Move/rename the file using the detected **_method_** (méthode - fr)
    4. Update all import/export directives that reference the old file
    5. Preserve relative imports when possible
''');
}

void _printError(String message) {
  print('❌ Error: $message');
}

bool _isValidDartFile(String filePath) {
  return filePath.endsWith('.dart') && filePath.isNotEmpty;
}
