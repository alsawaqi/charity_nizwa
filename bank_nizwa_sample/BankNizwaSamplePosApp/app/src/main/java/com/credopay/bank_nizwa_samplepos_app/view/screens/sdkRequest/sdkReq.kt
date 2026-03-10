package com.credopay.bank_nizwa_samplepos_app.view.screens.sdkRequest

import android.content.Context
import android.content.Intent
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.credopay.bank_nizwa_samplepos_app.constants.AppConstants.getIsSDKInitialized
import com.credopay.bank_nizwa_samplepos_app.view.component.CircleLoading
import com.credopay.bank_nizwa_samplepos_app.view.component.ComposeUtils.gradientBrush
import com.credopay.bank_nizwa_samplepos_app.view.component.StoragePermissionHandler
import com.credopay.dynamic.common.data.constant.CommonConstant
import com.credopay.dynamic.sdk.PaymentActivity
import com.credopay.dynamic.sdk.utils.UiUtils.secondaryColor
import com.google.gson.Gson
import org.json.JSONObject
import kotlin.jvm.java

@Composable
fun DemoPaymentRequest(paddingValues: PaddingValues, sdkReqViewModel: SDKReqViewModel){
    Column(modifier = Modifier.fillMaxSize().background(brush = gradientBrush).padding(paddingValues = paddingValues),
        verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally){
        var permissionChecked by rememberSaveable { mutableStateOf(false) }
        val cxt = LocalContext.current
        val state by sdkReqViewModel.sampleAppState.collectAsState()

        LaunchedEffect(state.toast) {
            if (state.toast != null){
                Toast.makeText(cxt, state.toast, Toast.LENGTH_SHORT).show()
                sdkReqViewModel.clearToast()
            }
        }

        if (!permissionChecked){
            StoragePermissionHandler { isGranted->
                permissionChecked = isGranted
                if(isGranted){
                    sdkReqViewModel.initializeSDK(cxt)
                }else sdkReqViewModel.handleEvent(SDKReqEvent.Error("Permission Denied!"))
            }
        }

        when{
            state.isLoading -> CircleLoading()
            state.err != null -> Text(text = state.err ?: "Something went wrong!", color = Color.White)
            else -> ContentView(cxt, sdkReqViewModel)
        }
    }
}

@Composable
fun ContentView(cxt: Context, sdkReqViewModel: SDKReqViewModel){
    val paymentLauncher =
        rememberLauncherForActivityResult(
            contract = ActivityResultContracts.StartActivityForResult()
        ) { result ->
            if (result.resultCode == CommonConstant.ActivityResultCodes.TRANS_RESULT) {
                val data = result.data?.getStringExtra("transStatus")
                println("Trans Res:=> $data}")
                if (data != null){
                    val json = JSONObject(data)
                    Toast.makeText(cxt, json.optString("message", "Invalid Response"), Toast.LENGTH_SHORT).show()
                }
            }
        }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(20.dp)
    ) {
        Spacer(Modifier.height(10.dp))

        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(20.dp),
            elevation = CardDefaults.cardElevation(8.dp)
        ) {
            Column(
                modifier = Modifier.padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {

                Text(
                    text = "Payment SDK",
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold
                )

                //To start payment
                Button(
                    onClick = {
                        if(getIsSDKInitialized()){
                            paymentLauncher.launch(Intent(cxt, PaymentActivity::class.java).apply {
                                val request = Gson().toJson(sdkReqViewModel.sampleReq)
                                putExtra("payment_request", request)
                                putExtra("app_name", "com.example.charity_nizwa"/*use your app package name*/)
                            })
                        }else Toast.makeText(cxt, "Prohibited", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(contentColor = Color.White, containerColor = secondaryColor),
                    shape = RoundedCornerShape(16.dp)
                ) {
                    Text("Start Payment")
                }
            }
        }

        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(20.dp),
            elevation = CardDefaults.cardElevation(6.dp)
        ) {
            Column(
                modifier = Modifier.padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {

                Text(
                    text = "SDK Features",
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 16.sp
                )

                // Serial no
                OutlinedButton(
                    onClick = {
                        sdkReqViewModel.handleEvent(SDKReqEvent.SerialNo)
                    },
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(14.dp)
                ) {
                    Text("Device Serial number")
                }

                // Location
                OutlinedButton(
                    onClick = {
                        sdkReqViewModel.handleEvent(SDKReqEvent.Location)
                    },
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(14.dp)
                ) {
                    Text("Device Location")
                }
            }
        }
    }
}
