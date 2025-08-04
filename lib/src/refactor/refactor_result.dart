/// Result of refactoring operation
class RefactorResult {
  final bool success;
  final String message;

  const RefactorResult.success(this.message) : success = true;
  const RefactorResult.failure(this.message) : success = false;
}
