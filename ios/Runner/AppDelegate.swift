import Flutter
import UIKit
import CryptoTokenKit
import os

@main
@objc class AppDelegate: FlutterAppDelegate {
    
    // Channel Name matching Dart side
    private let CHANNEL = "com.infineon.esim.lpa/hardware"
    private let logger = Logger(subsystem: "com.example.esim_lpa_flutter", category: "SmartCard")
    
    // State
    private var smartCard: TKSmartCard?
    private var smartCardSlot: TKSmartCardSlot?
    private var slotManager: TKSmartCardSlotManager?
    
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        
        // Register Plugins
        GeneratedPluginRegistrant.register(with: self)
        
        // Setup Method Channel
        let controller : FlutterViewController = window?.rootViewController as! FlutterViewController
        let hardwareChannel = FlutterMethodChannel(name: CHANNEL, binaryMessenger: controller.binaryMessenger)
        
        hardwareChannel.setMethodCallHandler({
            [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
            guard let self = self else { return }
            
            switch call.method {
            case "connect":
                self.connectToReader(result: result)
            case "disconnect":
                self.disconnectReader(result: result)
            case "transmit":
                if let args = call.arguments as? FlutterStandardTypedData {
                    self.transmitApdu(command: args.data, result: result)
                } else {
                    result(FlutterError(code: "INVALID_ARGUMENT", message: "APDU must be a byte array", details: nil))
                }
            default:
                result(FlutterMethodNotImplemented)
            }
        })
        
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
    
    // MARK: - Smart Card Logic
    
    private func connectToReader(result: @escaping FlutterResult) {
        // Init Slot Manager
        guard let manager = TKSmartCardSlotManager.default else {
            logger.error("CryptoTokenKit not supported or restricted.")
            result(FlutterError(code: "UNSUPPORTED", message: "Smart Card functionality restricted.", details: nil))
            return
        }
        self.slotManager = manager
        
        // Get available slots
        let slotNames = manager.slotNames
        if slotNames.isEmpty {
            logger.error("No Smart Card slots found.")
            result(FlutterError(code: "NO_READER", message: "No reader found. Please connect Identive reader.", details: nil))
            return
        }
        
        // Just pick the first reader found (Identive usually appears as one)
        guard let slotName = slotNames.first,
              let slot = manager.slotNamed(slotName) else {
            result(FlutterError(code: "SLOT_ERROR", message: "Could not access reader slot.", details: nil))
            return
        }
        
        self.smartCardSlot = slot
        logger.info("Connecting to slot: \(slotName)")
        
        // Connect to card in slot
        if let card = slot.makeSmartCard() {
            self.smartCard = card
            
            // Begin Session (Exclusive Access)
            card.beginSession { (success, error) in
                    let atr = card.atr.description
                    self.logger.info("Smart Card Connected. ATR: \(atr)")
                    result(nil) // Success
                } else {
                    self.logger.error("Failed to begin session: \(error?.localizedDescription ?? "Unknown error")")
                    self.smartCard = nil
                    result(FlutterError(code: "SESSION_ERROR", message: "Failed to connect to card: \(error?.localizedDescription ?? "Unknown")", details: nil))
                }
            }
        } else {
            // Card not inserted in reader?
            result(FlutterError(code: "NO_CARD", message: "Reader found but no card inserted?", details: nil))
        }
    }
    
    private func disconnectReader(result: @escaping FlutterResult) {
        if let card = self.smartCard {
            card.endSession() 
            self.smartCard = nil
            logger.info("Session ended.")
        }
        result(nil)
    }
    
    private func transmitApdu(command: Data, result: @escaping FlutterResult) {
        guard let card = self.smartCard else {
            result(FlutterError(code: "NOT_CONNECTED", message: "Reader not connected.", details: nil))
            return
        }
        
        // Transmit APDU
        card.transmit(command) { (response, error) in
            if let error = error {
                self.logger.error("Transmit Failed: \(error.localizedDescription)")
                result(FlutterError(code: "TRANSMIT_ERROR", message: error.localizedDescription, details: nil))
                return
            }
            
            if let response = response {
                self.logger.info("Transmitted APDU. Response len: \(response.count)")
                // Convert back to Flutter Typed Data
                result(FlutterStandardTypedData(bytes: response))
            } else {
                result(FlutterError(code: "EMPTY_RESPONSE", message: "Card returned no data.", details: nil))
            }
        }
    }
}
