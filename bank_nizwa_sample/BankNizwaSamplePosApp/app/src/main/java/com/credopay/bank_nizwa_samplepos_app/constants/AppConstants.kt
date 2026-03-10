package com.credopay.bank_nizwa_samplepos_app.constants

object AppConstants {
    private var isSDKInitialized = false

    internal fun setIsSDKInitialized(status: Boolean){
        isSDKInitialized = status
    }

    fun getIsSDKInitialized(): Boolean = isSDKInitialized
}