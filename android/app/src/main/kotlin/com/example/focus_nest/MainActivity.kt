package com.example.focus_nest

import android.app.AppOpsManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process
import android.provider.Settings
import android.telecom.TelecomManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    // Runs when the blocker pulls the student back
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.getBooleanExtra("caught", false)) channel?.invokeMethod("caught", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (Build.VERSION.SDK_INT >= 33) {
            requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 1)
        }
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "focusnest/blocker")
        channel!!.setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsageAccess" -> result.success(hasUsageAccess())
                    "hasOverlay" -> result.success(Settings.canDrawOverlays(this))
                    "openUsageSettings" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(null)
                    }
                    "openOverlaySettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                        )
                        result.success(null)
                    }
                    "getApps" -> result.success(getApps())
                    "getIcon" -> result.success(iconBytes(call.arguments as? String ?: ""))
                    "launchApp" -> {
                        val pkg = call.arguments as? String
                        val launch = if (pkg != null) packageManager.getLaunchIntentForPackage(pkg) else null
                        if (launch != null) {
                            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(launch)
                        }
                        result.success(null)
                    }
                    "startBlocking" -> {
                        val list = call.arguments as? List<*> ?: emptyList<Any>()
                        BlockerService.allowed = list.filterIsInstance<String>().toSet()
                        val i = Intent(this, BlockerService::class.java)
                        if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                        result.success(null)
                    }
                    "stopBlocking" -> {
                        stopService(Intent(this, BlockerService::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun hasUsageAccess(): Boolean {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun getApps(): List<Map<String, String>> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packageManager.queryIntentActivities(intent, 0)
            .map {
                mapOf(
                    "name" to it.loadLabel(packageManager).toString(),
                    "package" to it.activityInfo.packageName
                )
            }
            .filter { it["package"] != packageName }
            .distinctBy { it["package"] }
            .sortedBy { it["name"]!!.lowercase() }
    }

    // Draws an app's icon into a small PNG so Flutter can show it
    private fun iconBytes(pkg: String): ByteArray? {
        return try {
            val drawable = packageManager.getApplicationIcon(pkg)
            val size = 96
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, size, size)
            drawable.draw(canvas)
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        } catch (ex: Exception) {
            null
        }
    }
}

class BlockerService : Service() {
    companion object {
        var allowed: Set<String> = emptySet()
    }

    private val handler = Handler(Looper.getMainLooper())
    private var current = ""
    private val checker = object : Runnable {
        override fun run() {
            checkApp()
            handler.postDelayed(this, 1000)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        showNotification()
        handler.removeCallbacks(checker)
        handler.post(checker)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(checker)
        super.onDestroy()
    }

    private fun showNotification() {
        val channelId = "focus_channel"
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder: Notification.Builder
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(channelId, "Focus mode", NotificationManager.IMPORTANCE_LOW)
            )
            builder = Notification.Builder(this, channelId)
        } else {
            builder = Notification.Builder(this)
        }
        val notification = builder
            .setContentTitle("FocusNest is ON")
            .setContentText("Stay focused. Only study apps are allowed.")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(1, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(1, notification)
        }
    }

    private fun checkApp() {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val events = usm.queryEvents(now - 5000, now)
        val e = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            if (e.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) current = e.packageName
        }
        if (current.isEmpty() || current == packageName) return
        if (current in allowed || current in safeApps()) return

        val intent = Intent(this, MainActivity::class.java)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        intent.putExtra("caught", true)
        startActivity(intent)
    }

    // Apps that must always stay usable. The phone's home screen (launcher) is
    // included, because the student needs it to reach the study apps they picked.
    private fun safeApps(): Set<String> {
        val set = mutableSetOf(
            "com.android.systemui",
            "com.android.incallui",
            "com.google.android.permissioncontroller",
            "com.android.permissioncontroller",
            "com.sec.android.app.launcher",
            "com.google.android.apps.nexuslauncher",
            "com.miui.home",
            "com.android.launcher",
            "com.android.launcher3",
            "com.oppo.launcher",
            "com.realme.launcher",
            "com.vivo.launcher",
            "com.transsion.hilauncher",
            "com.oneplus.launcher",
            "com.huawei.android.launcher",
            "com.motorola.launcher3"
        )
        try {
            val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            val home = packageManager.resolveActivity(homeIntent, PackageManager.MATCH_DEFAULT_ONLY)
                ?.activityInfo?.packageName
            if (home != null) set.add(home)
        } catch (ex: Exception) {
        }
        try {
            val dialer = (getSystemService(Context.TELECOM_SERVICE) as TelecomManager).defaultDialerPackage
            if (dialer != null) set.add(dialer)
        } catch (ex: Exception) {
        }
        return set
    }
}