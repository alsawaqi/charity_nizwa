package com.credopay.bank_nizwa_samplepos_app.view

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import com.credopay.bank_nizwa_samplepos_app.ui.theme.BankNizwaSamplePosAppTheme
import com.credopay.bank_nizwa_samplepos_app.view.component.ComposeUtils.gradientBrush
import com.credopay.bank_nizwa_samplepos_app.view.screens.sdkRequest.DemoPaymentRequest
import com.credopay.bank_nizwa_samplepos_app.view.screens.sdkRequest.SDKReqViewModel
import com.credopay.dynamic.sdk.utils.UiUtils.primaryColor

class MainActivity : ComponentActivity() {
    private val sdkReqViewModel: SDKReqViewModel by viewModels()

    @OptIn(ExperimentalMaterial3Api::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            BankNizwaSamplePosAppTheme {
                Scaffold(topBar = {
                    TopAppBar(colors = TopAppBarDefaults.topAppBarColors(
                        containerColor = primaryColor,
                        titleContentColor = Color.White), title = {
                        Text(text = "Bank Nizwa Sample App")
                    })
                }, modifier = Modifier.fillMaxSize().background(brush = gradientBrush)) { innerPadding ->
                    DemoPaymentRequest(innerPadding, sdkReqViewModel)
                }
            }
        }
    }
}