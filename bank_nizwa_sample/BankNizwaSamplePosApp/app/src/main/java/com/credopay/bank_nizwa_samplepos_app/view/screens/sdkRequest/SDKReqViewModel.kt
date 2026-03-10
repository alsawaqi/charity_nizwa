package com.credopay.bank_nizwa_samplepos_app.view.screens.sdkRequest

import android.content.Context
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.credopay.bank_nizwa_samplepos_app.constants.AppConstants.setIsSDKInitialized
import com.credopay.bank_nizwa_samplepos_app.utils.AppUtils.getSerialNo
import com.credopay.bank_nizwa_samplepos_app.utils.AppUtils.loc
import com.credopay.bank_nizwa_samplepos_app.utils.AppUtils.passwordResetResponse
import com.credopay.dynamic.sdk.utils.PaymentUtils.sdkInit
import com.credopay.dynamic.sdk.utils.PaymentUtils.setupSDK
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

class SDKReqViewModel: ViewModel() {

    private val _sampleAppState: MutableStateFlow<SDKReqState> = MutableStateFlow(SDKReqState())
    val sampleAppState: StateFlow<SDKReqState> = _sampleAppState

    //Please call this fun before Starting any payment or using any features, only once per application lifecycle.
    internal fun initializeSDK(context: Context){
        viewModelScope.launch(Dispatchers.IO) {
            setupSDK(true, passwordResetResponse)
            sdkInit(data = null, contextProvider = { context.applicationContext },
                "com.example.charity_nizwa"/*use your app package name*/){ status, err ->
                println("Received SDK Init status: $status, $err")
                if (!status){
                    _sampleAppState.update { it.copy(isLoading = false, err = err) }
                }else {
                    _sampleAppState.update { it.copy(isLoading = false) }
                    setIsSDKInitialized(true)
                }
            }
        }
    }

    internal fun handleEvent(event: SDKReqEvent){
        when(event){
            is SDKReqEvent.Error -> _sampleAppState.update { it.copy(isLoading = false, err = event.msg) }
            is SDKReqEvent.SerialNo -> serialNo()
            is SDKReqEvent.Location -> loc()
        }
    }

    /*Follow the SDK integration doc*/
    internal val sampleReq = hashMapOf(
        "user_name" to "3000036332",
        "pass_wd" to "CRedo@@129",
        "transactionType" to "0", // Transaction type - purchase
        "amount" to "1500", // OMR 1.500
        "curn_no" to "A121212",
        "allow_retry" to true,
        "prod" to false, // set value as false in development
        "auto_print" to false,
        "allow_retry" to true,
        "app_version" to "3.2.2" // your app version
    )

    fun clearToast(){
        _sampleAppState.update { it.copy(toast = null) }
    }

    private fun serialNo(){
        viewModelScope.launch(Dispatchers.IO) {
            getSerialNo{ _, serialNo ->
                _sampleAppState.update { it.copy(toast = serialNo ?: "Unable to get serial no!") }
            }
        }
    }

    private fun loc(){
        viewModelScope.launch(Dispatchers.IO) {
            loc{ _, lat, long, err ->
                if (lat.isNotBlank() && long.isNotBlank()){
                    _sampleAppState.update { it.copy(toast = "Location: $lat $long") }
                }else _sampleAppState.update { it.copy(toast = err ?: "Unable to get location!") }
            }
        }
    }

}