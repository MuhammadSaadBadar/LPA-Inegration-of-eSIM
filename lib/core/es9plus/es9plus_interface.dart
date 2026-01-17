import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../util/log.dart';

class Es9PlusInterface {
  static const String TAG = "Es9PlusInterface";

  static const String INITIATE_AUTHENTICATION_PATH = "/gsma/rsp2/es9plus/initiateAuthentication";
  static const String AUTHENTICATE_CLIENT_PATH = "/gsma/rsp2/es9plus/authenticateClient";
  static const String GET_BOUND_PROFILE_PACKAGE_PATH = "/gsma/rsp2/es9plus/getBoundProfilePackage";
  static const String HANDLE_NOTIFICATION_PATH = "/gsma/rsp2/es9plus/handleNotification";
  static const String CANCEL_SESSION_PATH = "/gsma/rsp2/es9plus/cancelSession";

  final http.Client _client = http.Client();
  String? smdpAddress;

  void setSmdpAddress(String smdpAddress) {
    this.smdpAddress = smdpAddress;
  }

  Future<Map<String, dynamic>> initiateAuthentication(Map<String, dynamic> request) async {
    return _sendRequest(INITIATE_AUTHENTICATION_PATH, request);
  }

  Future<Map<String, dynamic>> authenticateClient(Map<String, dynamic> request) async {
    return _sendRequest(AUTHENTICATE_CLIENT_PATH, request);
  }
  
  Future<Map<String, dynamic>> getBoundProfilePackage(Map<String, dynamic> request) async {
    return _sendRequest(GET_BOUND_PROFILE_PACKAGE_PATH, request);
  }
  
  Future<Map<String, dynamic>> cancelSession(Map<String, dynamic> request) async {
    return _sendRequest(CANCEL_SESSION_PATH, request);
  }
  
  Future<void> handleNotification(Map<String, dynamic> request) async {
    await _sendRequest(HANDLE_NOTIFICATION_PATH, request, expectNoContent: true);
  }

  Future<Map<String, dynamic>> _sendRequest(String path, Map<String, dynamic> jsonBody, {bool expectNoContent = false}) async {
    if (smdpAddress == null) {
      throw Exception("SM-DP+ address is not available.");
    }

    Uri url = Uri.parse("https://$smdpAddress$path");
    Log.debug(TAG, "ES9+ -> $path : $jsonBody");

    try {
      var response = await _client.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "User-Agent": "gsma-rsp-lpa", // Standard User Agent often required
          "X-Admin-Protocol": "gsma-rsp-v2.2.0" // Version header often required
        },
        body: jsonEncode(jsonBody),
      );

      Log.debug(TAG, "ES9+ <- Status: ${response.statusCode}");
      
      if (expectNoContent) {
        if (response.statusCode == 204) return {};
        throw Exception("Error in $path: Expected 204 but got ${response.statusCode}");
      }
      
      if (response.statusCode == 200) {
        var jsonResponse = jsonDecode(response.body);
        Log.debug(TAG, "ES9+ <- Response: $jsonResponse");
        
        // Error checking on FunctionExecutionStatus inside the response
        _checkFunctionExecutionStatus(path, jsonResponse);
        
        return jsonResponse;
      } else {
        throw Exception("Error in $path: HTTP ${response.statusCode}");
      }
    } catch (e) {
      Log.error(msg: "Exception during ES9+ Request", error: e);
      rethrow;
    }
  }

  void _checkFunctionExecutionStatus(String functionName, Map<String, dynamic> response) {
    if (response.containsKey('header') && response['header'].containsKey('functionExecutionStatus')) {
      var statusObj = response['header']['functionExecutionStatus'];
      String status = statusObj['status'];
      
      if (status == 'Success' || status == 'WithWarning') {
        return;
      } else {
        throw Exception("Error in $functionName: FunctionExecutionStatus: $status");
      }
    }
    // Some implementations might not send header on errors or simple structure
    // throw Exception("Error in $functionName: FunctionExecutionStatus not found."); 
  }
}
