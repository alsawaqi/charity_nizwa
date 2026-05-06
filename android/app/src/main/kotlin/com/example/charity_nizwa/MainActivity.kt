package com.example.charity_nizwa

import android.app.Activity
import android.content.Intent
import android.util.Log
import com.credopay.dynamic.common.PasswordResetResponse
import com.credopay.dynamic.common.data.constant.CommonConstant
import com.credopay.dynamic.sdk.PaymentActivity
import com.credopay.dynamic.sdk.utils.PaymentUtils.checkSDKInit
import com.credopay.dynamic.sdk.utils.PaymentUtils.resetLoginSession
import com.credopay.dynamic.sdk.utils.PaymentUtils.sdkInit
import com.credopay.dynamic.sdk.utils.PaymentUtils.setSSLPins
import com.credopay.dynamic.sdk.utils.PaymentUtils.setupSDK
import com.google.gson.Gson
import com.google.gson.reflect.TypeToken
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import java.net.HttpURLConnection
import java.net.URL
import java.security.SecureRandom

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "BankNizwaSDK"
        private const val CHANNEL = "charity_indent"

        private const val METHOD_CONFIGURE           = "CONFIGURE"
        private const val METHOD_GET_SDK_STATUS      = "GET_SDK_STATUS"
        private const val METHOD_PAYMENT             = "PAYMENT"
        private const val METHOD_RESET_LOGIN_SESSION = "RESET_LOGIN_SESSION"
        private const val METHOD_SET_TERMINAL_CREDENTIALS = "SET_TERMINAL_CREDENTIALS"

        private const val EXTRA_PAYMENT_REQUEST = "payment_request"
        private const val EXTRA_APP_NAME        = "app_name"
        private const val EXTRA_TRANS_STATUS    = "transStatus"

        private const val PREFS_NAME               = "bank_nizwa_sdk"
        private const val PREF_API_BASE_URL        = "api_base_url"
        private const val PREF_BANK_DEVICE_CODE    = "bank_device_code"
        private const val PREF_TERMINAL_USERNAME   = "terminal_username"
        private const val PREF_TERMINAL_PASSWORD   = "terminal_password"
        private const val DEFAULT_PASSWORD_LENGTH  = 12

        private const val PAYMENT_REQUEST_CODE = 1001

        private const val ENABLE_DEBUG_LOGS = true
        private const val IS_PRODUCTION     = false

        private const val AUTO_PRINT_RECEIPT = false
        private const val ALLOW_RETRY        = true
        private const val APP_VERSION        = "1.0.0"

        private const val TRANSACTION_PURCHASE      = "0"
        private const val TRANSACTION_SALE_WITH_TIP = "2"

        private const val SSL_PIN_DEV  = "sha256/ofKZq88ArcOarWrA/f6LynHrJH4vJZfcrCXlg1omemk="
        private const val SSL_PIN_PROD = "sha256/w065fLW+9dBuGHirUR6drF5N2kVf65AzoW/8b62UsnY="

        // ← Replace these with the real credentials Bank Nizwa gave you
        private const val EMPTY_TERMINAL_USERNAME = ""
        private const val EMPTY_TERMINAL_PASSWORD = ""
    }

    private val gson  = Gson()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    @Volatile private var sdkSetupDone    = false
    @Volatile private var sdkInitDone     = false
    @Volatile private var sdkInitInFlight = false
    @Volatile private var sslPinsApplied  = false
    @Volatile private var currentApiBaseUrl: String = ""
    @Volatile private var currentBankDeviceCode: String = ""
    @Volatile private var currentTerminalUsername: String = EMPTY_TERMINAL_USERNAME
    @Volatile private var currentTerminalPassword: String = EMPTY_TERMINAL_PASSWORD

    private var pendingResult: MethodChannel.Result? = null
    private var pendingPaymentRequest: Map<String, Any?>? = null

    private data class SdkHttpBodyCapture(
        val body: Map<String, Any?>?,
        val status: String,
        val rawBody: String? = null
    )

    // ─── Flutter engine / channel wiring ──────────────────────────────────────

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        currentApiBaseUrl = loadStoredApiBaseUrl()
        currentBankDeviceCode = loadStoredBankDeviceCode()
        currentTerminalUsername = loadStoredTerminalUsername()
        currentTerminalPassword = loadStoredTerminalPassword()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    METHOD_CONFIGURE           -> handleConfigure(result)
                    METHOD_GET_SDK_STATUS      -> handleGetSdkStatus(result)
                    METHOD_PAYMENT             -> handlePayment(call, result)
                    METHOD_RESET_LOGIN_SESSION -> handleResetLoginSession(result)
                    METHOD_SET_TERMINAL_CREDENTIALS -> handleSetTerminalCredentials(call, result)
                    else                       -> result.notImplemented()
                }
            }
    }

    // ─── Activity result ──────────────────────────────────────────────────────
    // super MUST be called first so Flutter's own plugins receive their results,
    // then we handle our payment result code.

    @Suppress("OVERRIDE_DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == PAYMENT_REQUEST_CODE) {
            handlePaymentResult(resultCode, data)
        }
    }

    // ─── Payment launch ───────────────────────────────────────────────────────

    private fun startPaymentTransaction(
        amountBaisa: Int,
        tipsBaisa: Int,
        result: MethodChannel.Result
    ) {
            currentTerminalUsername = loadStoredTerminalUsername()
            currentTerminalPassword = loadStoredTerminalPassword()

            if (currentTerminalUsername.isBlank() || currentTerminalPassword.isBlank()) {
                result.error("MISSING_CREDENTIALS", "Terminal credentials are not configured", null)
                return
            }

            val curnNo          = generateCurn()
            val transactionType = if (tipsBaisa > 0) TRANSACTION_SALE_WITH_TIP else TRANSACTION_PURCHASE

            val paymentRequest = hashMapOf<String, Any>(
                "user_name"       to currentTerminalUsername,
                "pass_wd"         to currentTerminalPassword,
                "transactionType" to transactionType,
                "amount"          to amountBaisa.toString(),
                "curn_no"         to curnNo,
                "allow_retry"     to ALLOW_RETRY,
                "prod"            to IS_PRODUCTION,
                "auto_print"      to AUTO_PRINT_RECEIPT,
                "app_version"     to APP_VERSION
            )

            if (tipsBaisa > 0) paymentRequest["tipAmount"] = tipsBaisa.toString()

            val requestJson = gson.toJson(paymentRequest)
            Log.d(TAG, "Launching PaymentActivity. amount=$amountBaisa curn=$curnNo prod=$IS_PRODUCTION")

            pendingResult = result
            pendingPaymentRequest = sanitizeForReceipt(paymentRequest)

            val intent = Intent(this, PaymentActivity::class.java).apply {
                putExtra(EXTRA_PAYMENT_REQUEST, requestJson)
                putExtra(EXTRA_APP_NAME, applicationContext.packageName)
            }

            @Suppress("DEPRECATION")
            startActivityForResult(intent, PAYMENT_REQUEST_CODE)
    }

    // ─── Payment result handling ──────────────────────────────────────────────

    private fun handlePaymentResult(resultCode: Int, data: Intent?) {
        val result    = pendingResult ?: return
        pendingResult = null
        val requestSnapshot = pendingPaymentRequest
        pendingPaymentRequest = null
        val sdkHttpCapture = captureBankNizwaSendBodyFromLogcat()
        val sdkHttpSendBody = sdkHttpCapture.body

        val successCode = CommonConstant.ActivityResultCodes.TRANS_RESULT

        if (resultCode != successCode) {
            result.success(
                mapOf(
                    "status" to "cancelled",
                    "message" to "Payment cancelled or failed (resultCode=$resultCode)",
                    "errorCode" to "PAYMENT_CANCELLED",
                    "resultCode" to resultCode,
                    "bank_nizwa_request" to requestSnapshot,
                    "bank_nizwa_sdk_send_body" to sdkHttpSendBody,
                    "bank_nizwa_sdk_send_body_capture_status" to sdkHttpCapture.status,
                    "bank_nizwa_sdk_send_body_raw" to sdkHttpCapture.rawBody,
                    "bank_nizwa_activity_extras" to collectIntentExtras(data)
                )
            )
            return
        }

        val transStatusJson = data?.getStringExtra(EXTRA_TRANS_STATUS)
        if (transStatusJson.isNullOrBlank()) {
            result.success(
                mapOf(
                    "status" to false,
                    "message" to "Missing transaction status in response",
                    "errorCode" to "NO_TRANS_STATUS",
                    "resultCode" to resultCode,
                    "bank_nizwa_request" to requestSnapshot,
                    "bank_nizwa_sdk_send_body" to sdkHttpSendBody,
                    "bank_nizwa_sdk_send_body_capture_status" to sdkHttpCapture.status,
                    "bank_nizwa_sdk_send_body_raw" to sdkHttpCapture.rawBody,
                    "bank_nizwa_activity_extras" to collectIntentExtras(data)
                )
            )
            return
        }

        Log.d(TAG, "transStatus raw JSON: $transStatusJson")

        try {
            val type: java.lang.reflect.Type = object : TypeToken<Map<String, Any?>>() {}.type
            val transactionMap: Map<String, Any?> = gson.fromJson(transStatusJson, type)
            val enriched = LinkedHashMap<String, Any?>()
            enriched.putAll(transactionMap)
            enriched["bank_nizwa_trans_status_raw"] = transStatusJson
            enriched["bank_nizwa_request"] = requestSnapshot
            enriched["bank_nizwa_sdk_send_body"] = sdkHttpSendBody
            enriched["bank_nizwa_sdk_send_body_capture_status"] = sdkHttpCapture.status
            enriched["bank_nizwa_sdk_send_body_raw"] = sdkHttpCapture.rawBody
            enriched["bank_nizwa_activity_extras"] = collectIntentExtras(data)
            enriched["bank_nizwa_result_code"] = resultCode
            result.success(enriched)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to parse transStatus", e)
            result.success(
                mapOf(
                    "status" to false,
                    "message" to "Failed to parse transaction status",
                    "errorCode" to "PARSE_ERROR",
                    "errorMessage" to e.message,
                    "bank_nizwa_trans_status_raw" to transStatusJson,
                    "bank_nizwa_request" to requestSnapshot,
                    "bank_nizwa_sdk_send_body" to sdkHttpSendBody,
                    "bank_nizwa_sdk_send_body_capture_status" to sdkHttpCapture.status,
                    "bank_nizwa_sdk_send_body_raw" to sdkHttpCapture.rawBody,
                    "bank_nizwa_activity_extras" to collectIntentExtras(data),
                    "bank_nizwa_result_code" to resultCode
                )
            )
        }
    }

    private fun collectIntentExtras(data: Intent?): Map<String, Any?> {
        val extras = data?.extras ?: return emptyMap()
        val collected = LinkedHashMap<String, Any?>()

        for (key in extras.keySet()) {
            val value = extras.get(key)
            collected[key] = sanitizeValueForReceipt(key, value)
        }

        return collected
    }

    private fun captureBankNizwaSendBodyFromLogcat(): SdkHttpBodyCapture {
        return try {
            val logcatCommands = listOf(
                listOf("logcat", "-d", "--pid=${android.os.Process.myPid()}", "HTTPClient:I", "*:S"),
                listOf("logcat", "-d", "-v", "brief", "HTTPClient:I", "*:S"),
                listOf("logcat", "-d", "-v", "brief", "-t", "4000")
            )

            var lastReadStatus = "logcat returned no matching /transactions/v3.0/send body"
            var bodyJson: String? = null

            for (command in logcatCommands) {
                val logcat = runLogcatCommand(command)
                if (logcat.isBlank()) {
                    lastReadStatus = "logcat output was blank for command: ${command.joinToString(" ")}"
                    continue
                }

                bodyJson = extractLatestBankNizwaSendBody(logcat)
                if (bodyJson != null) {
                    lastReadStatus = "captured from command: ${command.joinToString(" ")}"
                    break
                }
            }

            if (bodyJson == null) {
                return SdkHttpBodyCapture(null, lastReadStatus)
            }

            val type: java.lang.reflect.Type = object : TypeToken<Map<String, Any?>>() {}.type
            SdkHttpBodyCapture(
                body = gson.fromJson<Map<String, Any?>>(bodyJson, type),
                status = lastReadStatus,
                rawBody = bodyJson
            )
        } catch (e: Exception) {
            Log.w(TAG, "Could not capture Bank Nizwa HTTP request body from logcat", e)
            SdkHttpBodyCapture(null, "capture failed: ${e.javaClass.simpleName}: ${e.message}")
        }
    }

    private fun runLogcatCommand(command: List<String>): String {
        return ProcessBuilder(command)
            .redirectErrorStream(true)
            .start()
            .inputStream
            .bufferedReader()
            .use { it.readText() }
    }

    private fun extractLatestBankNizwaSendBody(logcat: String): String? {
        val lines = logcat.lineSequence().toList()
        var requestLine = -1

        for (index in lines.indices) {
            if (
                lines[index].contains("REQUEST:") &&
                lines[index].contains("/transactions/v3.0/send")
            ) {
                requestLine = index
            }
        }

        if (requestLine < 0) return null

        var bodyStart = -1
        for (index in requestLine until lines.size) {
            val line = lines[index]
            if (line.contains("BODY START")) {
                bodyStart = index + 1
                break
            }
            if (line.contains("RESPONSE:")) return null
        }

        if (bodyStart < 0) return null

        val bodyLines = mutableListOf<String>()
        for (index in bodyStart until lines.size) {
            val line = lines[index]
            if (line.contains("BODY END")) break
            bodyLines.add(line.substringAfter("):", line).trim())
        }

        val body = bodyLines.joinToString("\n").trim()
        return body.takeIf { it.startsWith("{") && it.endsWith("}") }
    }

    private fun sanitizeForReceipt(source: Map<String, Any?>): Map<String, Any?> {
        val sanitized = LinkedHashMap<String, Any?>()
        source.forEach { (key, value) ->
            sanitized[key] = sanitizeValueForReceipt(key, value)
        }
        return sanitized
    }

    private fun sanitizeValueForReceipt(key: String, value: Any?): Any? {
        val normalizedKey = key.lowercase()
        if (
            normalizedKey.contains("pass") ||
            normalizedKey.contains("password") ||
            normalizedKey.contains("token") ||
            normalizedKey.contains("authorization")
        ) {
            return "***"
        }

        return when (value) {
            is Map<*, *> -> value.entries.associate { entry ->
                entry.key.toString() to sanitizeValueForReceipt(entry.key.toString(), entry.value)
            }
            is Iterable<*> -> value.mapIndexed { index, item ->
                sanitizeValueForReceipt("$key[$index]", item)
            }
            else -> value?.toString()
        }
    }

    // ─── SDK init ─────────────────────────────────────────────────────────────

    private fun handleConfigure(result: MethodChannel.Result) {
        scope.launch {
            try {
                val (ok, err) = ensureSdkInitialized()
                if (!ok) {
                    result.error("SDK_INIT_FAILED", err ?: "SDK init failed", null)
                    return@launch
                }
                result.success(mapOf("ok" to true, "message" to "SDK initialized successfully"))
            } catch (e: Exception) {
                Log.e(TAG, "SDK configuration failed", e)
                result.error("CONFIGURE_FAILED", e.message, null)
            }
        }
    }

    private fun handleGetSdkStatus(result: MethodChannel.Result) {
        result.success(
            mapOf(
                "initialized"    to (sdkInitDone && checkSDKInit()),
                "sslPinsApplied" to sslPinsApplied,
                "hasCredentials" to (currentTerminalUsername.isNotBlank() && currentTerminalPassword.isNotBlank())
            )
        )
    }

    private fun handleSetTerminalCredentials(call: MethodCall, result: MethodChannel.Result) {
        val apiBaseUrl = call.argument<String>("apiBaseUrl")?.trim().orEmpty()
        val deviceCode = call.argument<String>("deviceCode")?.trim()?.uppercase().orEmpty()
        val username = call.argument<String>("username")?.trim().orEmpty()
        val password = call.argument<String>("password")?.trim().orEmpty()
        val forceRefresh = call.argument<Boolean>("forceRefresh") == true

        if (username.isBlank() || password.isBlank()) {
            result.error("INVALID_CREDENTIALS", "Username and password are required", null)
            return
        }

        if (apiBaseUrl.isNotBlank()) {
            currentApiBaseUrl = apiBaseUrl
            persistApiBaseUrl(apiBaseUrl)
        }

        if (deviceCode.isNotBlank()) {
            currentBankDeviceCode = deviceCode
            persistBankDeviceCode(deviceCode)
        }

        currentTerminalUsername = username
        currentTerminalPassword = password
        persistTerminalUsername(username)
        persistTerminalPassword(password)
        Log.i(TAG, "Stored terminal credentials from API bridge")

        result.success(
            mapOf(
                "ok" to true,
                "deviceCode" to currentBankDeviceCode,
                "username" to currentTerminalUsername,
                "passwordSource" to "api",
                "forceRefresh" to forceRefresh
            )
        )
    }

    private fun handleResetLoginSession(result: MethodChannel.Result) {
        scope.launch {
            try {
                withContext(Dispatchers.IO) { resetLoginSession() }
                sdkInitDone     = false
                sdkInitInFlight = false
                sslPinsApplied  = false
                result.success(mapOf("ok" to true, "message" to "Login session reset"))
            } catch (e: Exception) {
                Log.e(TAG, "resetLoginSession failed", e)
                result.error("RESET_SESSION_FAILED", e.message, null)
            }
        }
    }

    private fun handlePayment(call: MethodCall, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("BUSY", "A payment is already in progress", null)
            return
        }

        val amount = call.argument<Int>("amount") ?: 0
        val tips   = call.argument<Int>("tips")   ?: 0

        if (amount <= 0) {
            result.error("INVALID_AMOUNT", "Amount must be greater than 0", null)
            return
        }

        if (currentTerminalUsername.isBlank() || currentTerminalPassword.isBlank()) {
            result.error("MISSING_CREDENTIALS", "Terminal credentials are not configured", null)
            return
        }

        scope.launch {
            try {
                val (ok, err) = ensureSdkInitialized()
                if (!ok) {
                    result.error("SDK_NOT_READY", err ?: "SDK not initialized", null)
                    return@launch
                }
                startPaymentTransaction(amount, tips, result)
            } catch (e: Exception) {
                Log.e(TAG, "Payment initiation failed", e)
                result.error("PAYMENT_FAILED", e.message, null)
            }
        }
    }

    private suspend fun ensureSdkInitialized(): Pair<Boolean, String?> =
        withContext(Dispatchers.IO) {
            if (sdkInitDone && checkSDKInit()) {
                if (!sslPinsApplied) {
                    if (!applySslPins()) return@withContext false to "Failed to apply SSL pins"
                }
                return@withContext true to null
            }

            if (!sdkSetupDone) {
                setupSDK(ENABLE_DEBUG_LOGS, passwordResetListener)
                sdkSetupDone = true
                Log.d(TAG, "setupSDK completed")
            }

            if (sdkInitInFlight) {
                repeat(20) {
                    if (sdkInitDone && checkSDKInit()) return@withContext true to null
                    Thread.sleep(150)
                }
            }

            sdkInitInFlight = true
            val deferred = CompletableDeferred<Pair<Boolean, String?>>()

            sdkInit(
                data            = null,
                contextProvider = { applicationContext },
                applicationContext.packageName
            ) { status, err ->
                if (status) sdkInitDone = true
                deferred.complete(status to err)
            }

            val (ok, err) = try {
                withTimeout(20_000) { deferred.await() }
            } catch (t: Throwable) {
                false to "SDK init timeout: ${t.message}"
            } finally {
                sdkInitInFlight = false
            }

            if (!ok) return@withContext false to (err ?: "SDK init failed")

            if (!applySslPins()) return@withContext false to "SSL pinning failed"

            return@withContext true to null
        }

    private fun applySslPins(): Boolean {
        if (sslPinsApplied) return true
        return try {
            val pins = if (IS_PRODUCTION) listOf(SSL_PIN_PROD) else listOf(SSL_PIN_DEV)
            val ok   = setSSLPins(pins = pins, isProduction = IS_PRODUCTION)
            if (ok) {
                sslPinsApplied = true
                Log.d(TAG, "SSL pins applied (prod=$IS_PRODUCTION)")
            } else {
                Log.e(TAG, "setSSLPins returned false")
            }
            ok
        } catch (e: Exception) {
            Log.e(TAG, "setSSLPins failed", e)
            false
        }
    }

    // ─── Password reset listener ──────────────────────────────────────────────

    @Volatile private var pendingNewTerminalPassword: String? = null

    private val passwordResetListener: PasswordResetResponse = object : PasswordResetResponse {
        override suspend fun onPasswordChangeResult(status: Boolean, err: String) {
            Log.d(TAG, "Password change result: status=$status err=$err")
    
            if (status) {
                // ✅ Only update current password after SDK confirms success
                pendingNewTerminalPassword?.let { newPwd ->
                    val previousPassword = currentTerminalPassword
                    val syncedToBackend = syncPasswordResetToBackend(previousPassword, newPwd)

                    currentTerminalPassword = newPwd
                    persistTerminalPassword(newPwd)
                    Log.i(TAG, "✅ Terminal password updated in memory after reset")
    
                    if (syncedToBackend) {
                        Log.i(TAG, "Bank Nizwa password reset synced to Laravel")
                    } else {
                        Log.e(TAG, "Bank Nizwa password reset was not synced to Laravel")
                    }
                }
            } else {
                Log.e(TAG, "❌ Password reset failed: $err")
            }
    
            pendingNewTerminalPassword = null
        }
    
        override suspend fun onPasswordReset(
            pwdRule: String,
            callback: suspend (newPassword: String) -> Unit
        ) {
            Log.w(TAG, "🔐 SDK requested password reset. Rule=$pwdRule")
    
            // For now, use a fixed strong password that likely matches policy.
            // (You can later replace this with UI input from Flutter.)
            val newPwd = generateStrongPassword(pwdRule)
    
            pendingNewTerminalPassword = newPwd
            callback(newPwd) // SDK waits max ~20s (per guide)
        }
    }

    private suspend fun syncPasswordResetToBackend(
        previousPassword: String,
        newPassword: String
    ): Boolean = withContext(Dispatchers.IO) {
        val apiBaseUrl = currentApiBaseUrl.ifBlank { loadStoredApiBaseUrl() }
        val deviceCode = currentBankDeviceCode.ifBlank { loadStoredBankDeviceCode() }
        val username = currentTerminalUsername.ifBlank { loadStoredTerminalUsername() }

        if (apiBaseUrl.isBlank() || deviceCode.isBlank() || username.isBlank()) {
            Log.e(TAG, "Cannot sync password reset: missing apiBaseUrl/deviceCode/username")
            return@withContext false
        }

        val endpoint = "${normalizeApiBaseUrl(apiBaseUrl)}/api/device-banks/password"
        val body = gson.toJson(
            mapOf(
                "device_code" to deviceCode,
                "username" to username,
                "current_password" to previousPassword,
                "new_password" to newPassword
            )
        )

        var connection: HttpURLConnection? = null
        return@withContext try {
            connection = (URL(endpoint).openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 10_000
                readTimeout = 10_000
                doOutput = true
                setRequestProperty("Accept", "application/json")
                setRequestProperty("Content-Type", "application/json; charset=utf-8")
            }

            connection.outputStream.use { stream ->
                stream.write(body.toByteArray(Charsets.UTF_8))
            }

            val responseCode = connection.responseCode
            if (responseCode in 200..299) {
                true
            } else {
                val errorBody = connection.errorStream?.bufferedReader()?.use { it.readText() }
                Log.e(TAG, "Password sync failed: HTTP $responseCode $errorBody")
                false
            }
        } catch (e: Exception) {
            Log.e(TAG, "Password sync request failed", e)
            false
        } finally {
            connection?.disconnect()
        }
    }

    private fun generateStrongPassword(length: Int = 14): String {
        val upper   = "ABCDEFGHJKLMNPQRSTUVWXYZ"
        val lower   = "abcdefghijkmnpqrstuvwxyz"
        val digits  = "23456789"
        val symbols = "@#\$%&*_-!"
        val all     = upper + lower + digits + symbols
        val r       = SecureRandom()
        val chars   = CharArray(length)
        chars[0] = upper[r.nextInt(upper.length)]
        chars[1] = lower[r.nextInt(lower.length)]
        chars[2] = digits[r.nextInt(digits.length)]
        chars[3] = symbols[r.nextInt(symbols.length)]
        for (i in 4 until length) chars[i] = all[r.nextInt(all.length)]
        for (i in chars.indices) {
            val j = r.nextInt(chars.size); val t = chars[i]; chars[i] = chars[j]; chars[j] = t
        }
        return String(chars)
    }

    // ─── Helpers ─────────────────────────────────────────────────────────────

    private fun generateStrongPassword(pwdRule: String): String {
        val policy = parsePasswordPolicy(pwdRule)
        val upper   = "ABCDEFGHJKLMNPQRSTUVWXYZ"
        val lower   = "abcdefghijkmnpqrstuvwxyz"
        val digits  = "23456789"
        val symbols = "@#\$%&*_-!"
        val all     = upper + lower + digits + symbols
        val random  = SecureRandom()
        val chars   = mutableListOf<Char>()

        repeat(policy.minUppercase) { chars += upper[random.nextInt(upper.length)] }
        repeat(policy.minLowercase) { chars += lower[random.nextInt(lower.length)] }
        repeat(policy.minDigits) { chars += digits[random.nextInt(digits.length)] }
        repeat(policy.minSymbols) { chars += symbols[random.nextInt(symbols.length)] }

        while (chars.size < policy.minLength) {
            chars += all[random.nextInt(all.length)]
        }

        for (i in chars.lastIndex downTo 1) {
            val j = random.nextInt(i + 1)
            val t = chars[i]
            chars[i] = chars[j]
            chars[j] = t
        }

        return chars.joinToString("")
    }

    private data class PasswordPolicy(
        val minLength: Int,
        val minUppercase: Int,
        val minLowercase: Int,
        val minDigits: Int,
        val minSymbols: Int
    )

    private fun parsePasswordPolicy(pwdRule: String): PasswordPolicy {
        val minUppercase = readRuleCount(pwdRule, """at least\s+(\d+)\s+uppercase""", 2)
        val minLowercase = readRuleCount(pwdRule, """at least\s+(\d+)\s+lowercase""", 2)
        val minDigits = readRuleCount(pwdRule, """at least\s+(\d+)\s+(?:digit|number)""", 2)
        val minSymbols = readRuleCount(pwdRule, """at least\s+(\d+)\s+(?:special|symbol)""", 2)
        val requestedLength = readRuleCount(
            pwdRule,
            """(?:minimum|min)\s+length(?:\s+of)?\s+(\d+)""",
            readRuleCount(pwdRule, """at least\s+(\d+)\s+characters""", DEFAULT_PASSWORD_LENGTH)
        )
        val minLength = maxOf(requestedLength, minUppercase + minLowercase + minDigits + minSymbols)

        return PasswordPolicy(
            minLength = minLength,
            minUppercase = minUppercase,
            minLowercase = minLowercase,
            minDigits = minDigits,
            minSymbols = minSymbols
        )
    }

    private fun readRuleCount(pwdRule: String, pattern: String, defaultValue: Int): Int =
        Regex(pattern, RegexOption.IGNORE_CASE)
            .find(pwdRule)
            ?.groupValues
            ?.getOrNull(1)
            ?.toIntOrNull()
            ?: defaultValue

    private fun normalizeApiBaseUrl(apiBaseUrl: String): String =
        apiBaseUrl.trim().trimEnd('/')

    private fun loadStoredApiBaseUrl(): String {
        val storedApiBaseUrl = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(PREF_API_BASE_URL, "")
            ?.trim()

        return storedApiBaseUrl.orEmpty()
    }

    private fun loadStoredBankDeviceCode(): String {
        val storedDeviceCode = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(PREF_BANK_DEVICE_CODE, "")
            ?.trim()
            ?.uppercase()

        return storedDeviceCode.orEmpty()
    }

    private fun loadStoredTerminalPassword(): String {
        val storedPassword = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(PREF_TERMINAL_PASSWORD, EMPTY_TERMINAL_PASSWORD)
            ?.trim()

        return if (storedPassword.isNullOrEmpty()) EMPTY_TERMINAL_PASSWORD else storedPassword
    }

    private fun loadStoredTerminalUsername(): String {
        val storedUsername = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(PREF_TERMINAL_USERNAME, EMPTY_TERMINAL_USERNAME)
            ?.trim()

        return if (storedUsername.isNullOrEmpty()) EMPTY_TERMINAL_USERNAME else storedUsername
    }

    private fun persistApiBaseUrl(apiBaseUrl: String) {
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putString(PREF_API_BASE_URL, normalizeApiBaseUrl(apiBaseUrl))
            .apply()
    }

    private fun persistBankDeviceCode(deviceCode: String) {
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putString(PREF_BANK_DEVICE_CODE, deviceCode.trim().uppercase())
            .apply()
    }

    private fun persistTerminalUsername(username: String) {
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putString(PREF_TERMINAL_USERNAME, username)
            .apply()
    }

    private fun persistTerminalPassword(password: String) {
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putString(PREF_TERMINAL_PASSWORD, password)
            .apply()
    }

    private fun generateCurn(): String =
        (System.currentTimeMillis() % 10_000_000).toString().padStart(7, '0')
}
