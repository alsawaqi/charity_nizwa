package com.credopay.bank_nizwa_samplepos_app.view.component

import androidx.compose.ui.graphics.Brush
import com.credopay.dynamic.sdk.utils.UiUtils.primaryColor
import com.credopay.dynamic.sdk.utils.UiUtils.secondaryColor

object ComposeUtils{
    val gradientBrush = Brush.linearGradient(colorStops = arrayOf(0.4f to secondaryColor,
    0.85f to primaryColor))
}