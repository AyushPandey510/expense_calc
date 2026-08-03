package com.example.expense_calc

import android.Manifest
import android.content.ContentResolver
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.provider.Settings
import android.provider.Telephony
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

class SmsPlugin(private val activity: FlutterActivity) : MethodCallHandler {

    companion object {
        private const val CHANNEL = "com.example.expense_calc/sms"
        private const val REQUEST_SMS_PERMISSION = 1001
    }

    private var pendingResult: Result? = null
    private var hasRequestedPermission = false

    fun registerWith(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getAllSms" -> {
                getAllSms(result)
            }
            "getRecentSms" -> {
                val days = call.argument<Int>("days") ?: 30
                val limit = call.argument<Int?>("limit")
                getRecentSms(result, days, limit)
            }
            "requestSmsPermission" -> {
                requestSmsPermission(result)
            }
            "hasSmsPermission" -> {
                result.success(hasSmsPermission())
            }
            "isSmsPermissionPermanentlyDenied" -> {
                result.success(isSmsPermissionPermanentlyDenied())
            }
            "openAppSettings" -> {
                openAppSettings()
                result.success(true)
            }
            else -> {
                result.notImplemented()
            }
        }
    }

    private fun hasSmsPermission(): Boolean =
        ContextCompat.checkSelfPermission(activity, Manifest.permission.READ_SMS) ==
            PackageManager.PERMISSION_GRANTED

    /**
     * True when the user previously denied SMS access AND Android won't show
     * the rationale dialog again (i.e. the "don't ask again" case) — so the
     * only way forward is the system Settings screen.
     */
    private fun isSmsPermissionPermanentlyDenied(): Boolean {
        if (hasSmsPermission()) return false
        return hasRequestedPermission &&
            !ActivityCompat.shouldShowRequestPermissionRationale(
                activity,
                Manifest.permission.READ_SMS,
            )
    }

    private fun openAppSettings() {
        try {
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:${activity.packageName}"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
        } catch (e: Exception) {
            try {
                val fallback = Intent(Settings.ACTION_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                activity.startActivity(fallback)
            } catch (ignored: Exception) {
                // Nothing else we can do.
            }
        }
    }

    private fun requestSmsPermission(result: Result) {
        if (hasSmsPermission()) {
            result.success(true)
            return
        }

        hasRequestedPermission = true
        pendingResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS),
            REQUEST_SMS_PERMISSION
        )
    }

    private fun getAllSms(result: Result) {
        getRecentSms(result, 365, null) // Default to 1 year for getAllSms
    }

    private fun getRecentSms(result: Result, days: Int, limit: Int?) {
        if (!hasSmsPermission()) {
            result.error("PERMISSION_DENIED", "SMS permission not granted", null)
            return
        }

        try {
            val smsList = mutableListOf<Map<String, Any>>()
            val contentResolver: ContentResolver = activity.contentResolver
            val uri: Uri = Telephony.Sms.CONTENT_URI

            val projection = arrayOf(
                Telephony.Sms._ID,
                Telephony.Sms.ADDRESS,
                Telephony.Sms.BODY,
                Telephony.Sms.DATE,
                Telephony.Sms.TYPE
            )

            val selection: String?
            val selectionArgs: Array<String>?

            if (days > 0) {
                val currentTime = System.currentTimeMillis()
                val daysInMillis = days * 24 * 60 * 60 * 1000L
                val dateThreshold = currentTime - daysInMillis
                selection = "${Telephony.Sms.DATE} > ?"
                selectionArgs = arrayOf(dateThreshold.toString())
            } else {
                selection = null
                selectionArgs = null
            }

            val sortOrder = if (limit != null) {
                "${Telephony.Sms.DATE} DESC LIMIT $limit"
            } else {
                "${Telephony.Sms.DATE} DESC"
            }

            val cursor: Cursor? = contentResolver.query(
                uri,
                projection,
                selection,
                selectionArgs,
                sortOrder
            )

            cursor?.use {
                val addressIndex = it.getColumnIndex(Telephony.Sms.ADDRESS)
                val bodyIndex = it.getColumnIndex(Telephony.Sms.BODY)
                val dateIndex = it.getColumnIndex(Telephony.Sms.DATE)

                while (it.moveToNext()) {
                    val address = if (addressIndex >= 0) it.getString(addressIndex) else ""
                    val body = if (bodyIndex >= 0) it.getString(bodyIndex) else ""
                    val date = if (dateIndex >= 0) it.getLong(dateIndex) else 0L

                    val smsMap = mapOf(
                        "sender" to (address ?: ""),
                        "body" to (body ?: ""),
                        "date" to date
                    )
                    smsList.add(smsMap)
                }
            }

            result.success(smsList)
        } catch (e: Exception) {
            result.error("SMS_READ_ERROR", "Failed to read SMS: ${e.message}", null)
        }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode == REQUEST_SMS_PERMISSION) {
            val granted = grantResults.isNotEmpty() &&
                          grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingResult?.success(granted)
            pendingResult = null
        }
    }
}
