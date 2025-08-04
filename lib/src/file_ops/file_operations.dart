/// File operations abstraction
abstract interface class FileOperations {
  Future<bool> moveFile(String oldPath, String newPath);
}
