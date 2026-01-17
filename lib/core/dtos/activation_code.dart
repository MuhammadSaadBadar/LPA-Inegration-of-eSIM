class ActivationCode {
  String? activationCode;
  bool isValid = false;
  String? acFormat;
  String? smdpServer;
  String? matchingId;
  String? smdpOid;
  String? confirmationCodeRequiredFlag;

  ActivationCode(String barcode) {
    isValid = _parseActivationCode(barcode);
  }

  bool _parseActivationCode(String barcode) {
    bool validity = false;

    // Remove trailing "LPA:" if present
    activationCode = barcode.replaceFirst("LPA:", "");

    List<String> parts = activationCode!.split("\$");
    if ((parts.length >= 3) && (parts.length <= 5)) {
      acFormat = parts[0];
      smdpServer = parts[1];
      matchingId = parts[2];

      // AC_Format must be "1"
      validity = (acFormat == "1");

      // All first three parts must be non-empty
      validity = validity && (acFormat!.isNotEmpty && smdpServer!.isNotEmpty && matchingId!.isNotEmpty);

      if (parts.length >= 4) {
        smdpOid = parts[3];
      }

      // If AC has 4 $s the SMDP OID must be non-empty
      if (parts.length == 4) {
        validity = validity && (smdpOid!.isNotEmpty);
      }

      // If AC has 5 $s the CC required flag must be non-empty
      if (parts.length == 5) {
        confirmationCodeRequiredFlag = parts[4];
        validity = validity && (confirmationCodeRequiredFlag!.isNotEmpty);
      }

      // Last character shall not be a $
      String lastCharacter = activationCode!.substring(activationCode!.length - 1);
      validity = validity && (lastCharacter != "\$");
    }

    return validity;
  }

  @override
  String toString() {
    return activationCode ?? "N/A";
  }
}
