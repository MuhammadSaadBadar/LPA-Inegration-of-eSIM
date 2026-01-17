class EuiccInfo {
  final String eid;
  final String? svn;
  final Map<String, dynamic> rawData;

  EuiccInfo({required this.eid, this.svn, this.rawData = const {}});
}
