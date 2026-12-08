class BackupInspectionResult {
  const BackupInspectionResult({
    required this.isValid,
    required this.daysTracked,
    required this.totalDonePrayers,
    required this.totalRemainingDebt,
    this.createdAt,
    this.errorMessage,
    this.stagingPath,
    this.sourceLabel,
  });

  final bool isValid;
  final int daysTracked;
  final int totalDonePrayers;
  final int totalRemainingDebt;
  final DateTime? createdAt;
  final String? errorMessage;
  final String? stagingPath;
  final String? sourceLabel;

  static BackupInspectionResult invalid(String message) => BackupInspectionResult(
    isValid: false,
    daysTracked: 0,
    totalDonePrayers: 0,
    totalRemainingDebt: 0,
    errorMessage: message,
  );
}
