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

    // 과일을 선택한 시점부터 화면이 켜져 있는 동안의 앱 사용 시간 계산
    fun getUsageTimeSince(startTime: Long): Long {

        val endTime = System.currentTimeMillis()

        val usageStatsManager =
            context.getSystemService(Context.USAGE_STATS_SERVICE)
                    as UsageStatsManager

        // 시작 시간보다 24시간 전부터 이벤트를 조회
        // 시작 시점에 이미 사용 중이던 앱과 화면 상태를 확인하기 위함
        val queryStartTime = maxOf(
            0L,
            startTime - 24 * 60 * 60 * 1000L
        )

        val events = usageStatsManager.queryEvents(
            queryStartTime,
            endTime
        )

        val event = android.app.usage.UsageEvents.Event()

        // 현재 화면이 켜져 있는지 확인
        var screenInteractive = true

        // 현재 사용 중인 앱의 액티비티 개수
        val activeActivities = mutableMapOf<String, Int>()

        // 실제 사용 시간 합계
        var totalUsageTime = 0L

        // 마지막 이벤트 시간
        var lastEventTime = queryStartTime

        while (events.hasNextEvent()) {

            events.getNextEvent(event)

            val eventTime = event.timeStamp

            // 이전 이벤트부터 현재 이벤트까지의 시간 계산
            if (screenInteractive && activeActivities.isNotEmpty()) {

                val countStartTime = maxOf(
                    lastEventTime,
                    startTime
                )

                if (eventTime > countStartTime) {
                    totalUsageTime += eventTime - countStartTime
                }
            }

            // 화면이 켜진 경우
            if (event.eventType ==
                android.app.usage.UsageEvents.Event.SCREEN_INTERACTIVE
            ) {
                screenInteractive = true
            }

            // 화면이 꺼진 경우
            if (event.eventType ==
                android.app.usage.UsageEvents.Event.SCREEN_NON_INTERACTIVE
            ) {
                screenInteractive = false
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

                // Buggie와 홈 화면은 사용 시간에서 제외
                val isExcluded =
                    packageName == context.packageName ||
                            packageName == "com.google.android.apps.nexuslauncher"

                // 앱이 화면에 나타난 경우
                if (isForeground && !isExcluded) {
                    activeActivities[packageName] =
                        (activeActivities[packageName] ?: 0) + 1
                }

                if (isBackground && !isExcluded) {
                    val count =
                        (activeActivities[packageName] ?: 0) - 1

                    if (count <= 0) {
                        activeActivities.remove(packageName)
                    } else {
                        activeActivities[packageName] = count
                    }
                }
            }

            lastEventTime = eventTime
        }

        // 마지막 이벤트 이후 현재까지의 시간 계산
        if (screenInteractive && activeActivities.isNotEmpty()) {

            val countStartTime = maxOf(
                lastEventTime,
                startTime
            )

            if (endTime > countStartTime) {
                totalUsageTime += endTime - countStartTime
            }
        }

        return totalUsageTime
    }
}