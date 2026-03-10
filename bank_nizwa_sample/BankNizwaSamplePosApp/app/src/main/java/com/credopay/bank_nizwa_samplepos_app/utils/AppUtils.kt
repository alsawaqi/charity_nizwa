package com.credopay.bank_nizwa_samplepos_app.utils

import com.credopay.dynamic.common.PasswordResetResponse
import com.credopay.dynamic.sdk.utils.PaymentUtils.checkSDKInit
import com.credopay.dynamic.sdk.utils.PaymentUtils.deviceSerialNo
import com.credopay.dynamic.sdk.utils.PaymentUtils.getDeviceLocation
import kotlinx.coroutines.delay

object AppUtils {
    internal val passwordResetResponse: PasswordResetResponse = object: PasswordResetResponse {
        override suspend fun onPasswordChangeResult(status: Boolean, err: String) {
            // Here you will get password reset result
            println("Sample App:=> password change res: $status, $err")
        }


        override suspend fun onPasswordReset(
            pwdRule: String,
            callback: suspend (newPassword: String) -> Unit
        ) {
            // Here you can implement your UI to get new password to reset
            println("Sample App:=> please enter new pwd")
            delay(4000)
            callback("ABcced@@129")
        }
    }

    internal suspend fun getSerialNo(callback: suspend (status: Boolean, serialNo: String?) -> Unit){
        if(checkSDKInit()){
            deviceSerialNo(callback)
        }else callback(false, "SDK not initialized")
    }

    internal suspend fun loc(callback: suspend (status: Boolean, lat: String, long: String, error: String?) -> Unit){
        if(checkSDKInit()){
            getDeviceLocation(callback)
        }else callback(false, "", "", "SDK not initialized")
    }
}