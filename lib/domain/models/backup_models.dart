class BackupInspectionResult {
  const BackupInspectionResult({
    required this.isValid,
    required this.daysTracked,
    required this.totalDonePrayers,
    required this.totalRemainingDebt,
    this.totalSunnahsCompleted = 0,
    this.createdAt,
    this.errorMessage,
    this.stagingPath,
    this.sourceLabel,
    this.sourcePath,
    this.deleteStagingOnRestore = false,
  });

  final bool isValid;
  final int daysTracked;
  final int totalDonePrayers;
  final int totalRemainingDebt;
  final int totalSunnahsCompleted;
  final DateTime? createdAt;
  final String? errorMessage;
  final String? stagingPath;
  final String? sourceLabel;
  final String? sourcePath;
  final bool deleteStagingOnRestore;

  static BackupInspectionResult invalid(String message) =>
      BackupInspectionResult(
        isValid: false,
        daysTracked: 0,
        totalDonePrayers: 0,
        totalRemainingDebt: 0,
        errorMessage: message,
      );
}

/// A `YYYY-MM-DD.db` file stored inside `Muslim Pack/backups`.
class AutoBackupFile {
  const AutoBackupFile({
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.backupDate,
  });

  final String name;
  final String path;
  final int sizeBytes;
  final DateTime modifiedAt;

  /// Local midnight parsed from the date-based filename.
  final DateTime backupDate;
}

enum AutoBackupStatus {
  created,
  alreadyExists,
  skippedDisabled,
  permissionRequired,
  notOnboarded,
  failed,
}

class AutoBackupResult {
  const AutoBackupResult(this.status, {this.path, this.error});

  final AutoBackupStatus status;
  final String? path;
  final String? error;

  bool get isSuccess =>
      status == AutoBackupStatus.created ||
      status == AutoBackupStatus.alreadyExists;
}
