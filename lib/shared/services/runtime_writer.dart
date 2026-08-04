import 'dart:io';
import 'runtime_write_service.dart';

/// DEPRECATED — Runtime Write compatibility wrapper (PR43).
///
/// The ONE official Runtime write entry point is [RuntimeWriteService]. This
/// class is kept only so existing callers keep compiling; every method
/// delegates to [RuntimeWriteService.instance]. New code must call
/// `RuntimeWriteService.instance` directly.
@Deprecated(
  'Use RuntimeWriteService.instance instead. RuntimeWriter is a deprecated '
  'wrapper kept for compatibility.',
)
class RuntimeWriter {
  /// Delegates to [RuntimeWriteService.instance.prepareReportFile].
  @Deprecated('Use RuntimeWriteService.instance.prepareReportFile instead.')
  File? prepareReportFile(String department) =>
      RuntimeWriteService.instance.prepareReportFile(department);

  /// Delegates to [RuntimeWriteService.instance.writeReport].
  @Deprecated('Use RuntimeWriteService.instance.writeReport instead.')
  Future<String?> write({
    required String department,
    required String markdown,
    File? target,
  }) =>
      RuntimeWriteService.instance.writeReport(
        department: department,
        markdown: markdown,
        target: target,
      );
}
