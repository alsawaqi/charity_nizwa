package com.credopay.bank_nizwa_samplepos_app.view.screens.sdkRequest

sealed class SDKReqEvent {
    data class Error(val msg: String): SDKReqEvent()
    data object SerialNo: SDKReqEvent()
    data object Location: SDKReqEvent()
}