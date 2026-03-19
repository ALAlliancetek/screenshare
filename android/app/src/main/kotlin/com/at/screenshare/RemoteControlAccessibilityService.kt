package com.at.screenshare

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.view.accessibility.AccessibilityEvent
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.content.Intent

class RemoteControlAccessibilityService : AccessibilityService() {
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // No-op: events are not used for injection
    }

    override fun onInterrupt() {
        // No-op
    }

    companion object {
        var instance: RemoteControlAccessibilityService? = null
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        val info = AccessibilityServiceInfo()
        info.eventTypes = AccessibilityEvent.TYPE_TOUCH_INTERACTION_START or AccessibilityEvent.TYPE_TOUCH_INTERACTION_END
        info.feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
        info.flags = AccessibilityServiceInfo.DEFAULT
        info.notificationTimeout = 100
        serviceInfo = info
        Log.d("RemoteControlService", "Accessibility Service connected")
    }

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        instance = null
        return super.onUnbind(intent)
    }

    // Example method to inject touch event (to be called from host logic)
    fun injectTouchEvent(x: Float, y: Float) {
        Handler(Looper.getMainLooper()).post {
            Log.d("RemoteControlService", "Inject touch at ($x, $y)")
            val path = Path()
            path.moveTo(x, y)
            
            // A zero-length path with a short duration represents a perfect tap. 
            // Avoid lineTo which can cause 3rd party apps to misinterpret the tap as a drag/scroll.
            val gesture = GestureDescription.Builder()
                .addStroke(GestureDescription.StrokeDescription(path, 0, 50))
                .build()
            val dispatched = dispatchGesture(gesture, null, null)
            Log.d("RemoteControlService", "Gesture dispatched: $dispatched")
        }
    }

    fun injectSwipeEvent(startX: Float, startY: Float, endX: Float, endY: Float, durationMs: Long = 400) {
        Handler(Looper.getMainLooper()).post {
            Log.d("RemoteControlService", "Inject swipe from ($startX, $startY) to ($endX, $endY) duration $durationMs ms")
            val path = Path()
            path.moveTo(startX, startY)
            path.lineTo(endX, endY)
            val gesture = GestureDescription.Builder()
                .addStroke(GestureDescription.StrokeDescription(path, 0, durationMs))
                .build()
            val dispatched = dispatchGesture(gesture, null, null)
            Log.d("RemoteControlService", "Swipe gesture dispatched: $dispatched")
        }
    }
}
