package com.psk.nbjp

import io.flutter.embedding.android.FlutterFragmentActivity

// The health plugin casts the host activity to androidx.activity.ComponentActivity
// in onAttachedToActivity. FlutterActivity is not one, so it must be
// FlutterFragmentActivity or the plugin fails to register.
class MainActivity : FlutterFragmentActivity()
