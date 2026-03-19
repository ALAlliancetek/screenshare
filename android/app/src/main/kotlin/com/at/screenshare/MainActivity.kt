package com.at.screenshare

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val REQUEST_MEDIA_PROJECTION = 1001
    private var resultData: Intent? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "media_projection_service")
            .setMethodCallHandler { call, result ->
                if (call.method == "startMediaProjectionService") {
                    val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                    val intent = mpm.createScreenCaptureIntent()
                    startActivityForResult(intent, REQUEST_MEDIA_PROJECTION)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // --- Remote control MethodChannel ---
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "remote_control_service")
            .setMethodCallHandler { call, result ->
                if (call.method == "injectTouchEvent") {
                    val args = call.arguments as? Map<*, *>
                    val type = args?.get("type") as? String
                    val windowManager = getSystemService(Context.WINDOW_SERVICE) as android.view.WindowManager
                    val metrics = android.util.DisplayMetrics()
                    windowManager.defaultDisplay.getRealMetrics(metrics)
                    val realWidth = metrics.widthPixels.toFloat()
                    val realHeight = metrics.heightPixels.toFloat()
                    
                    val x = if (args?.containsKey("xPct") == true) {
                        (args["xPct"] as Number).toFloat() * realWidth
                    } else {
                        (args?.get("x") as? Number)?.toFloat() ?: 0f
                    }
                    val y = if (args?.containsKey("yPct") == true) {
                        (args["yPct"] as Number).toFloat() * realHeight
                    } else {
                        (args?.get("y") as? Number)?.toFloat() ?: 0f
                    }
                    
                    val dx = (args?.get("dx") as? Number)?.toFloat() ?: 0f
                    val dy = (args?.get("dy") as? Number)?.toFloat() ?: 0f
                    val durationMs = (args?.get("durationMs") as? Number)?.toLong() ?: 400L
                    // Find the running AccessibilityService instance
                    val service = RemoteControlAccessibilityService.instance
                    if (service != null) {
                        when (type) {
                            "tap" -> service.injectTouchEvent(x, y)
                            "swipe" -> {
                                // If absolute coordinates are provided, use them; otherwise, use dx/dy from center
                                val hasAbs = (args.containsKey("startX") && args.containsKey("startY") && args.containsKey("endX") && args.containsKey("endY")) || 
                                             (args.containsKey("startXPct") && args.containsKey("startYPct") && args.containsKey("endXPct") && args.containsKey("endYPct"))
                                if (hasAbs) {
                                    val startX = if (args.containsKey("startXPct")) {
                                        (args["startXPct"] as Number).toFloat() * realWidth
                                    } else {
                                        (args["startX"] as? Number)?.toFloat() ?: 0f
                                    }
                                    val startY = if (args.containsKey("startYPct")) {
                                        (args["startYPct"] as Number).toFloat() * realHeight
                                    } else {
                                        (args["startY"] as? Number)?.toFloat() ?: 0f
                                    }
                                    val endX = if (args.containsKey("endXPct")) {
                                        (args["endXPct"] as Number).toFloat() * realWidth
                                    } else {
                                        (args["endX"] as? Number)?.toFloat() ?: 0f
                                    }
                                    val endY = if (args.containsKey("endYPct")) {
                                        (args["endYPct"] as Number).toFloat() * realHeight
                                    } else {
                                        (args["endY"] as? Number)?.toFloat() ?: 0f
                                    }
                                    service.injectSwipeEvent(startX, startY, endX, endY, durationMs)
                                } else {
                                    val startX = realWidth / 2f
                                    val startY = realHeight / 2f
                                    val endX = startX + dx
                                    val endY = startY + dy
                                    service.injectSwipeEvent(startX, startY, endX, endY, durationMs)
                                }
                            }
                            "action" -> {
                                val actionDesc = args["action"] as? String
                                val actionInt = when (actionDesc) {
                                    "home" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME
                                    "back" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK
                                    "recents" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_RECENTS
                                    "notifications" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_NOTIFICATIONS
                                    else -> -1
                                }
                                if (actionInt != -1) {
                                    val success = service.performGlobalAction(actionInt)
                                    Log.d("RemoteControlService", "Global action $actionDesc dispatched: $success")
                                }
                            }
                        }
                        result.success(null)
                    } else {
                        Log.e("MainActivity", "RemoteControlAccessibilityService not running or not accessible")
                        result.error("service_unavailable", "AccessibilityService not running", null)
                    }
                } else if (call.method == "checkAccessibilityService") {
                    val service = RemoteControlAccessibilityService.instance
                    result.success(service != null)
                } else if (call.method == "requestAccessibilityService") {
                    val intent = Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS)
                    intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    startActivity(intent)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_MEDIA_PROJECTION && resultCode == Activity.RESULT_OK && data != null) {
            resultData = data
            val serviceIntent = Intent(this, MediaProjectionService::class.java)
            serviceIntent.putExtra("resultData", resultData)
            startForegroundService(serviceIntent)
        }
    }
}
