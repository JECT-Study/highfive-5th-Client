package com.ject.highfive

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createDefaultNotificationChannel()
    }

    /**
     * 서버 푸시가 쓰는 기본 알림 채널 (BE 알림 연동 가이드 3-1). 서버는 채널을 지정하지 않으므로
     * AndroidManifest의 default_notification_channel_id로 이 채널을 쓰게 하고, 배너가 뜨도록 중요도를 높인다.
     * 이미 있으면 그대로 둔다 (사용자가 바꾼 설정을 덮지 않는다).
     */
    private fun createDefaultNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            DEFAULT_NOTIFICATION_CHANNEL_ID,
            "알림",
            NotificationManager.IMPORTANCE_HIGH,
        )
        getSystemService(NotificationManager::class.java)
            ?.createNotificationChannel(channel)
    }

    companion object {
        /** AndroidManifest의 default_notification_channel_id와 같아야 한다. */
        const val DEFAULT_NOTIFICATION_CHANNEL_ID = "highfive_default"
    }
}
