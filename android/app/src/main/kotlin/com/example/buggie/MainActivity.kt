package com.example.buggie

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.provider.Settings.ACTION_USAGE_ACCESS_SETTINGS
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.buggie/overlay"

    private lateinit var usageStatsHelper: UsageStatsHelper

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        usageStatsHelper = UsageStatsHelper(this)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                // 다른 앱 위에 표시 권한 요청
                "requestOverlayPermission" -> {
                    if (hasOverlayPermission()) {
                        result.success(true)
                    } else {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                        result.success(false)
                    }
                }

                // 오버레이 실행
                "showTestOverlay" -> {
                    if (!hasOverlayPermission()) {
                        result.success(false)
                    } else {
                        val intent = Intent(
                            this,
                            OverlayService::class.java
                        )

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }

                        result.success(true)
                    }
                }

                // 오버레이 종료
                "hideOverlay" -> {
                    stopService(
                        Intent(this, OverlayService::class.java)
                    )
                    result.success(true)
                }

                // 사용 정보 접근 권한 확인
                "checkUsagePermission" -> {
                    result.success(
                        usageStatsHelper.hasUsageStatsPermission()
                    )
                }

                // 사용 정보 접근 설정 화면 이동
                "requestUsagePermission" -> {
                    val intent = Intent(
                        ACTION_USAGE_ACCESS_SETTINGS
                    )
                    startActivity(intent)
                    result.success(true)
                }

                // 과일 선택 시점부터 스마트폰 사용 시간 가져오기
                "getUsageTimeSince" -> {
                    if (usageStatsHelper.hasUsageStatsPermission()) {

                        val startTime = call.argument<Long>("startTime")

                        if (startTime == null) {
                            result.error(
                                "INVALID_START_TIME",
                                "시작 시간이 전달되지 않았습니다.",
                                null
                            )
                        } else {
                            val usageTime =
                                usageStatsHelper.getUsageTimeSince(startTime)

                            result.success(usageTime)
                        }

                    } else {
                        result.error(
                            "NO_PERMISSION",
                            "사용 정보 접근 권한이 없습니다.",
                            null
                        )
                    }
                }


                // 애벌레 수를 지정해서 오버레이 실행
                "setOverlayBugCount" -> {
                    if (!hasOverlayPermission()) {
                        result.success(false)
                    } else {
                        val count = call.argument<Int>("count") ?: 1

                        val intent = Intent(
                            this,
                            OverlayService::class.java
                        ).apply {
                            putExtra("bugCount", count.coerceIn(0, 6))
                        }

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }

                        result.success(true)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    // 오버레이 권한 확인
    private fun hasOverlayPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                Settings.canDrawOverlays(this)
    }
}