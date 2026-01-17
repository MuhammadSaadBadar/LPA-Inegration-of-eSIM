class PendingNotification {
  final int seqNumber;
  final String profileManagementOperation; // e.g. "install", "enable", "disable", "delete"
  final String iccid;

  PendingNotification({
    required this.seqNumber,
    required this.profileManagementOperation,
    required this.iccid,
  });
}
