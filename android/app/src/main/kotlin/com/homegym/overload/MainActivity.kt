package com.homegym.overload

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (not FlutterActivity) so the health plugin can use
// registerForActivityResult for Health Connect permission requests.
class MainActivity : FlutterFragmentActivity()
