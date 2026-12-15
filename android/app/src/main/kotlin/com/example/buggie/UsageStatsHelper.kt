package com.example.buggie

import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build
import android.os.Process

class UsageStatsHelper(private val context: Context) {

    // 사용 정보 접근 권한 확인
    fun hasUsageStatsPermission(): Boolean {

        val appOps = context.getSystemService(Context.APP_OPS_SERVICE)
                as AppOpsManager

        val mode = appOps.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            context.packageName
        )

        return mode == AppOpsManager.MODE_ALLOWED
    }

    // 스마트폰 사용 시간 계산
    fun getUsageTimeSince(startTime: Long): Long {

        val endTime = System.currentTimeMillis()

        val usageStatsManager =
            context.getSystemService(Context.USAGE_STATS_SERVICE)
                    as UsageStatsManager

        val events = usageStatsManager.queryEvents(
            startTime,
            endTime
        )

        val event = android.app.usage.UsageEvents.Event()

        // 화면이 켜져 있는지 확인
        var screenInteractive = true

        // 잠금 화면인지 확인
        var keyguardShowing = false

        // START를 누른 순간 Buggie 화면에 있다고 가정
        var currentPackage: String? = context.packageName

        var totalUsageTime = 0L
        var lastEventTime = startTime

        while (events.hasNextEvent()) {

            events.getNextEvent(event)

            val eventTime = event.timeStamp

            // 이전 이벤트부터 현재 이벤트까지 시간 계산
            val isLauncher =
                currentPackage == "com.google.android.apps.nexuslauncher"

            if (
                screenInteractive &&
                !keyguardShowing &&
                currentPackage != null &&
                !isLauncher
            ) {
                val countStartTime = maxOf(lastEventTime, startTime)

                if (eventTime > countStartTime) {
                    totalUsageTime += eventTime - countStartTime
                }
            }

            // 화면 켜짐
            if (
                event.eventType ==
                android.app.usage.UsageEvents.Event.SCREEN_INTERACTIVE
            ) {
                screenInteractive = true
            }

            // 화면 꺼짐
            if (
                event.eventType ==
                android.app.usage.UsageEvents.Event.SCREEN_NON_INTERACTIVE
            ) {
                screenInteractive = false
            }

            // 잠금 화면 표시
            if (
                event.eventType ==
                android.app.usage.UsageEvents.Event.KEYGUARD_SHOWN
            ) {
                keyguardShowing = true
            }

            // 잠금 화면 해제
            if (
                event.eventType ==
                android.app.usage.UsageEvents.Event.KEYGUARD_HIDDEN
            ) {
                keyguardShowing = false
            }

            val packageName = event.packageName

            if (packageName != null) {

                // 앱이 화면에 나타난 경우
                val isForeground =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        event.eventType ==
                                android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED
                    } else {
                        event.eventType ==
                                android.app.usage.UsageEvents.Event.MOVE_TO_FOREGROUND
                    }

                // 앱이 화면에서 사라진 경우
                val isBackground =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        event.eventType ==
                                android.app.usage.UsageEvents.Event.ACTIVITY_PAUSED
                    } else {
                        event.eventType ==
                                android.app.usage.UsageEvents.Event.MOVE_TO_BACKGROUND
                    }

                if (isForeground) {
                    currentPackage = packageName
                }

                if (
                    isBackground &&
                    currentPackage == packageName
                ) {
                    currentPackage = null
                }
            }

            lastEventTime = eventTime
        }

        // 마지막 이벤트부터 현재까지 시간 계산
        val isLauncher =
            currentPackage == "com.google.android.apps.nexuslauncher"

        if (
            screenInteractive &&
            !keyguardShowing &&
            currentPackage != null &&
            !isLauncher
        ) {
            val countStartTime = maxOf(lastEventTime, startTime)

            if (endTime > countStartTime) {
                totalUsageTime += endTime - countStartTime
            }
        }

        return totalUsageTime
    }
}