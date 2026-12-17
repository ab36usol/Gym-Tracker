package de.alexander.gym_tracker

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Rest timer notifications while the app is in the background
 * (Dart: lib/core/platform/rest_notifications.dart).
 *
 * - A silent, ongoing countdown notification (system chronometer, no
 *   updates needed) while the rest runs.
 * - An exact alarm at the end of the rest; [RestAlarmReceiver] replaces the
 *   countdown with a "Pause vorbei" notification (sound + vibration).
 *
 * Exact alarms: USE_EXACT_ALARM (API 33+, granted at install) /
 * SCHEDULE_EXACT_ALARM (API 31-32). Falls back to an inexact alarm if the
 * system still refuses.
 */
object RestTimerNotifications {
    private const val CHANNEL_COUNTDOWN = "rest_countdown"
    private const val CHANNEL_DONE = "rest_done"
    private const val ID_COUNTDOWN = 1001
    private const val ID_DONE = 1002
    private const val REQUEST_ALARM = 2001
    private const val REQUEST_OPEN = 2002

    fun schedule(context: Context, endsAtMillis: Long) {
        cancel(context)
        val now = System.currentTimeMillis()
        if (endsAtMillis <= now) return
        ensureChannels(context)
        val countdown = builder(context, CHANNEL_COUNTDOWN)
            .setContentTitle("Pause läuft")
            .setContentText("Du wirst benachrichtigt, wenn es weitergeht.")
            .setWhen(endsAtMillis)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_STOPWATCH)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            countdown.setTimeoutAfter(endsAtMillis - now)
        }
        notificationManager(context).notify(ID_COUNTDOWN, countdown.build())
        val alarms = context.getSystemService(AlarmManager::class.java)
        val pending = alarmIntent(context)
        val exactAllowed =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        if (exactAllowed) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endsAtMillis, pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endsAtMillis, pending)
        }
    }

    fun cancel(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(alarmIntent(context))
        val manager = notificationManager(context)
        manager.cancel(ID_COUNTDOWN)
        manager.cancel(ID_DONE)
    }

    /** Called by [RestAlarmReceiver] when the rest is over. */
    fun showDone(context: Context) {
        ensureChannels(context)
        val manager = notificationManager(context)
        manager.cancel(ID_COUNTDOWN)
        manager.notify(
            ID_DONE,
            builder(context, CHANNEL_DONE)
                .setContentTitle("Pause vorbei")
                .setContentText("Weiter geht's mit dem nächsten Satz!")
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_ALARM)
                .setDefaults(Notification.DEFAULT_ALL)
                .setPriority(Notification.PRIORITY_HIGH)
                .build(),
        )
    }

    private fun builder(context: Context, channel: String): Notification.Builder {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_rest)
            .setColor(0xFFD32F2F.toInt())
            .setContentIntent(openAppIntent(context))
            .setVisibility(Notification.VISIBILITY_PUBLIC)
    }

    private fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = notificationManager(context)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_COUNTDOWN,
                "Pause (Countdown)",
                NotificationManager.IMPORTANCE_LOW,
            ).apply { description = "Restzeit der Satzpause, ohne Ton." },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_DONE,
                "Pause vorbei",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Meldung mit Ton und Vibration am Ende der Pause."
                enableVibration(true)
            },
        )
    }

    private fun notificationManager(context: Context) =
        context.getSystemService(NotificationManager::class.java)

    private fun alarmIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST_ALARM,
        Intent(context, RestAlarmReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun openAppIntent(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        REQUEST_OPEN,
        Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

/** Fires at the end of the rest (registered in the manifest, not exported). */
class RestAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        RestTimerNotifications.showDone(context)
    }
}
