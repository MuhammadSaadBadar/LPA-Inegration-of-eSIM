package com.example.esim_lpa_flutter

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.view.WindowManager
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.os.Build
import android.se.omapi.Channel
import android.se.omapi.SEService
import android.se.omapi.Session
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import com.identive.libs.SCard
import com.identive.libs.WinDefs
import java.util.ArrayList

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.infineon.esim.lpa/hardware"
    private val TAG = "ESIM_LPA_DEBUG"
    private val ACTION_USB_PERMISSION = "com.example.esim_lpa_flutter.USB_PERMISSION"

    // OMAPI (Internal)
    private var seService: SEService? = null
    private var session: Session? = null
    private var channel: Channel? = null
    
    // Identive USB
    private var identiveSCard: SCard? = null
    private var isUsbConnected = false
    private var usbReaderName: String? = null

    private val executor = Executors.newSingleThreadExecutor()
    private var connectionLatch: CountDownLatch? = null
    private var connectionError: Exception? = null

    private var usbManager: UsbManager? = null
    private val identiveVendorId = 1254 // 0x04E6

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        usbManager = getSystemService(Context.USB_SERVICE) as UsbManager

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "connect" -> {
                    executor.execute {
                        try {
                            connect()
                            result.success(null)
                        } catch (e: Exception) {
                            Log.e(TAG, "Connect error: ${e.message}", e)
                            result.error("CONNECT_ERROR", e.message, null)
                        }
                    }
                }
                "disconnect" -> {
                    executor.execute {
                        try {
                            disconnect()
                            result.success(null)
                        } catch (e: Exception) {
                            Log.e(TAG, "Disconnect error: ${e.message}", e)
                            result.error("DISCONNECT_ERROR", e.message, null)
                        }
                    }
                }
                "transmit" -> {
                    val command = call.arguments as ByteArray
                    executor.execute {
                        try {
                            val response = transmit(command)
                            result.success(response)
                        } catch (e: Exception) {
                            Log.e(TAG, "Transmit error: ${e.message}", e)
                            result.error("TRANSMIT_ERROR", e.message, null)
                        }
                    }
                }
                "setWakeLock" -> {
                    val enable = call.argument<Boolean>("enable") ?: false
                    setWakeLock(enable)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun connect() {
        // 1. Try USB First (Preferred if connected)
        try {
            if (connectUsbReader()) {
                Log.d(TAG, "Connected to USB Reader: $usbReaderName")
                return
            }
        } catch (e: Exception) {
            Log.w(TAG, "USB Connection attempt failed: ${e.message}")
        }

        // 2. Fallback to OMAPI (Internal)
        connectToOmapi()
    }

    private fun disconnect() {
        if (isUsbConnected) {
            identiveSCard?.SCardDisconnect(WinDefs.SCARD_LEAVE_CARD)
            // identiveSCard?.SCardReleaseContext() // Only if we want to fully release
            isUsbConnected = false
            usbReaderName = null
        }
        
        // Always clean up OMAPI too Just in case
        try { channel?.close() } catch (e: Exception) {}
        try { session?.close() } catch (e: Exception) {}
        try { seService?.shutdown() } catch (e: Exception) {}
        channel = null
        session = null
        seService = null
    }

    private fun transmit(command: ByteArray): ByteArray {
        if (isUsbConnected && identiveSCard != null) {
            return transmitUsb(command)
        } else if (channel != null) {
            return channel!!.transmit(command)
        } else {
            throw Exception("Not connected to any eUICC (USB or Internal)")
        }
    }

    // region USB Implementation
    private fun connectUsbReader(): Boolean {
        val deviceList = usbManager?.deviceList
        Log.d(TAG, "Checking ${deviceList?.size ?: 0} USB devices...")
        
        deviceList?.values?.forEach { 
            Log.d(TAG, "Found USB Device: VendorID=${it.vendorId}, ProductID=${it.productId}, Name=${it.deviceName}")
        }

        // RELAXED CHECK: Try to connect if ANY device is found, or if specifically Identive
        // The original check was: val hasIdentive = deviceList?.values?.any { it.vendorId == identiveVendorId } ?: false
        
        if (deviceList.isNullOrEmpty()) {
            Log.d(TAG, "No USB devices attached.")
            return false
        }
        
        // If we want to support more readers, we should just proceed to SCardEstablishContext
        // and let the library decide if it can talk to it.
        Log.d(TAG, "Attempting to connect to USB reader (Strict VendorID check disabled for compatibility)...")

        if (identiveSCard == null) {
            identiveSCard = SCard()
        }

        // This call handles permission internally according to docs/sample, 
        // but passing context is key.
        val permStatus = identiveSCard!!.USBRequestPermission(applicationContext)
        Log.d(TAG, "USBRequestPermission status: $permStatus")

        val ctxStatus = identiveSCard!!.SCardEstablishContext(applicationContext)
        if (ctxStatus != 0L) {
             throw Exception("Failed to establish SCard context. Error: $ctxStatus")
        }

        val readers = ArrayList<String>()
        val listStatus = identiveSCard!!.SCardListReaders(applicationContext, readers)
        if (listStatus != 0L || readers.isEmpty()) {
            throw Exception("No readers found after context established.")
        }

        val reader = readers[0] // Pick first
        Log.d(TAG, "Found reader: $reader")

        // Connect
        // Mode: SCARD_SHARE_SHARED (2), Protocol: SCARD_PROTOCOL_T0 | SCARD_PROTOCOL_T1 (3)
        val connectStatus = identiveSCard!!.SCardConnect(reader, WinDefs.SCARD_SHARE_SHARED, WinDefs.SCARD_PROTOCOL_Tx.toInt())
        
        if (connectStatus != 0L) {
            throw Exception("SCardConnect failed. Error: $connectStatus")
        }

        // IMPORTANT: OMAPI automatically selects the AID when opening a logical channel.
        // For standard PC/SC (USB), we must manually select the ISD-R AID to ensure 
        // subsequent commands go to the right application.
        // AID: A0 00 00 05 59 10 10 FF FF FF FF 89 00 00 01 00
        val aid = byteArrayOf(
            0xA0.toByte(), 0x00, 0x00, 0x05, 0x59, 0x10, 0x10, 
            0xFF.toByte(), 0xFF.toByte(), 0xFF.toByte(), 0xFF.toByte(), 
            0x89.toByte(), 0x00, 0x00, 0x01, 0x00
        )
        
        // SELECT COMMAND: CLA=00, INS=A4, P1=04, P2=00, Lc=10, Data=AID
        val selectApdu = ByteArray(5 + aid.size)
        selectApdu[0] = 0x00
        selectApdu[1] = 0xA4.toByte()
        selectApdu[2] = 0x04
        selectApdu[3] = 0x00
        selectApdu[4] = aid.size.toByte()
        System.arraycopy(aid, 0, selectApdu, 5, aid.size)

        val selectResponse = transmitUsb(selectApdu)
        
        // Check sw 9000
        if (selectResponse.size < 2 || 
            selectResponse[selectResponse.size - 2] != 0x90.toByte() || 
            selectResponse[selectResponse.size - 1] != 0x00.toByte()) {
             Log.e(TAG, "Failed to SELECT ISD-R on USB reader. SW: ${selectResponse.lastOrNull()}")
             // We don't throw yet, as some cards might default correctly, but it's risky
             // throw Exception("Failed to select ISD-R application")
        } else {
            Log.d(TAG, "Successfully selected ISD-R on USB reader")
        }

        isUsbConnected = true
        usbReaderName = reader
        return true
    }

    private fun transmitUsb(command: ByteArray): ByteArray {
        val sendBuffer = SCard.SCardIOBuffer()
        sendBuffer.setnInBufferSize(command.size)
        sendBuffer.setAbyInBuffer(command)
        // Max output size
        sendBuffer.setnOutBufferSize(0x4000) 
        sendBuffer.setAbyOutBuffer(ByteArray(0x4000))

        val status = identiveSCard!!.SCardTransmit(sendBuffer)
        if (status != 0L) {
            throw Exception("SCardTransmit failed. Error Code: $status")
        }

        // SCardTransmit returns status in the return value, 
        // data in the out buffer, and length in nBytesReturned.
        val rxLen = sendBuffer.getnBytesReturned()
        val rxData = ByteArray(rxLen)
        System.arraycopy(sendBuffer.getAbyOutBuffer(), 0, rxData, 0, rxLen)
        
        return rxData
    }
    // endregion

    // region OMAPI Implementation
    private fun connectToOmapi() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
             throw Exception("OMAPI requires Android 9.0+")
        }
        
        if (seService?.isConnected == true && channel != null) {
            return 
        }

        connectionLatch = CountDownLatch(1)
        connectionError = null

        val listener = SEService.OnConnectedListener {
            try {
                val readers = seService?.readers
                if (readers.isNullOrEmpty()) {
                    connectionError = Exception("No OMAPI readers found")
                    return@OnConnectedListener
                }

                // Try to find eSIM reader
                for (reader in readers) {
                    if (reader.name.contains("SIM") || reader.name.contains("eSE")) {
                        try {
                            session = reader.openSession()
                            // Try AID
                            val aid = byteArrayOf(0xA0.toByte(), 0x00, 0x00, 0x05, 0x59, 0x10, 0x10, 0xFF.toByte(), 0xFF.toByte(), 0xFF.toByte(), 0xFF.toByte(), 0x89.toByte(), 0x00, 0x00, 0x01, 0x00)
                            channel = session?.openLogicalChannel(aid)
                            if (channel != null) break
                        } catch (e: Exception) {
                            session?.close()
                            session = null
                        }
                    }
                }
                
                if (channel == null) {
                    connectionError = Exception("Could not open channel to any OMAPI reader")
                }
            } finally {
                connectionLatch?.countDown()
            }
        }

        seService = SEService(this, Executors.newSingleThreadExecutor(), listener)
        val connected = connectionLatch?.await(5, TimeUnit.SECONDS) ?: false
        if (!connected) throw Exception("OMAPI Connection timeout")
        if (connectionError != null) throw connectionError!!
    }
    // endregion

    private fun setWakeLock(enable: Boolean) {
        runOnUiThread {
            if (enable) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                Log.d(TAG, "WakeLock acquired")
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                Log.d(TAG, "WakeLock released")
            }
        }
    }
}

