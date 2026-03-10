package com.credopay.bank_nizwa_samplepos_app.view.component

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat

@Composable
fun CircleLoading(){
    Column(modifier = Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally){
        CircularProgressIndicator(modifier = Modifier.size(50.dp), trackColor = Color.White)
        Spacer(modifier = Modifier.height(7.dp))
        Text(text = "Please wait", color = Color.White)
    }
}

@Composable
fun StoragePermissionHandler(
    onPermissionGrantRes: (status: Boolean) -> Unit) {
    val context = LocalContext.current
    val activity = context as Activity

    /* For < Android 11 */
    val legacyPermissionLauncher =
        rememberLauncherForActivityResult(
            ActivityResultContracts.RequestMultiplePermissions()
        ) { result ->
            val granted = result.values.all { it }
            if (granted) {
                onPermissionGrantRes(true)
            }else {
                onPermissionGrantRes(false)
            }
        }

    /* For Android 11+ */
    val manageAllFilesLauncher =
        rememberLauncherForActivityResult(
            ActivityResultContracts.StartActivityForResult()
        ) {
            if (Environment.isExternalStorageManager()) {
                onPermissionGrantRes(true)
            }else onPermissionGrantRes(false)
        }

    LaunchedEffect(Unit) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (Environment.isExternalStorageManager()) {
                onPermissionGrantRes(true)
            } else {
                val intent = Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION
                ).apply {
                    data = Uri.parse("package:${activity.packageName}")
                }
                manageAllFilesLauncher.launch(intent)
            }
        } else {
            val permission = Manifest.permission.READ_EXTERNAL_STORAGE
            if (ContextCompat.checkSelfPermission(context, permission)
                == PackageManager.PERMISSION_GRANTED) {
                onPermissionGrantRes(true)
            } else {
                legacyPermissionLauncher.launch(arrayOf(permission))
            }
        }
    }
}


