package de.alexander.gym_tracker

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * Reminders before planned trainings
 * (Dart: lib/core/platform/reminder_scheduler.dart).
 *
 * The app sends the complete list of pending reminders on every change;
 * it is stored in SharedPreferences, so earlier alarms can be cancelled and
 * [TrainingReminderBootReceiver] can restore them after a reboot or an app
 * update (alarms do not survive either).
 */
object TrainingReminders {
    private const val PREFS = "training_reminders"
    private const val KEY_PENDING = "pending"
    private const val CHANNEL = "training_reminders"
    private const val NOTIFICATION_BASE = 100_000
    private const val REQUEST_OPEN = 2003
    const val EXTRA_ID = "id"

    data class Reminder(val id: Int, val at: Long, val title: String, val body: String) {
        fun toJson(): JSONObject = JSONObject()
            .put("id", id).put("at", at).put("title", title).put("body", body)

        companion object {
            fun fromJson(o: JSONObject) = Reminder(
                o.getInt("id"), o.getLong("at"), o.getString("title"), o.getString("body"),
            )
        }
    }

    /** Replaces all pending reminders with [reminders]. */
    fun sync(context: Context, reminders: List<Reminder>) {
        for (old in load(context)) {
            alarms(context).cancel(alarmIntent(context, old.id))
        }
        save(context, reminders)
        scheduleAll(context, reminders)
    }

    /** After a reboot / app update: re-arm the stored future reminders. */
    fun restore(context: Context) {
        val now = System.currentTimeMillis()
        val pending = load(context).filter { it.at > now }
        save(context, pending)
        scheduleAll(context, pending)
    }

    /** Called by [TrainingReminderReceiver] at the reminder time. */
    fun show(context: Context, id: Int) {
        val all = load(context)
        val reminder = all.firstOrNull { it.id == id } ?: return
        save(context, all.filter { it.id != id })
        ensureChannel(context)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        notificationManager(context).notify(
            NOTIFICATION_BASE + id,
            builder
                .setSmallIcon(R.drawable.ic_stat_reminder)
                .setColor(0xFFD32F2F.toInt())
                .setContentTitle(reminder.title)
                .setContentText(reminder.body)
                .setStyle(Notification.BigTextStyle().bigText(reminder.body))
                .setContentIntent(openAppIntent(context))
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .build(),
        )
    }

    private fun scheduleAll(context: Context, reminders: List<Reminder>) {
        val now = System.currentTimeMillis()
        val alarms = alarms(context)
        val exactAllowed =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        for (r in reminders) {
            if (r.at <= now) continue
            val pending = alarmIntent(context, r.id)
            if (exactAllowed) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, r.at, pending)
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, r.at, pending)
            }
        }
    }

    private fun load(context: Context): List<Reminder> {
        val raw = prefs(context).getString(KEY_PENDING, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            (0 until array.length()).map { Reminder.fromJson(array.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun save(context: Context, reminders: List<Reminder>) {
        val array = JSONArray()
        for (r in reminders) array.put(r.toJson())
        prefs(context).edit().putString(KEY_PENDING, array.toString()).apply()
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        notificationManager(context).createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                "Trainingserinnerungen",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply { description = "Erinnert an geplante Trainings aus dem Kalender." },
        )
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun alarms(context: Context) = context.getSystemService(AlarmManager::class.java)

    private fun notificationManager(context: Context) =
        context.getSystemService(NotificationManager::class.java)

    /** One PendingIntent per reminder id (distinguished by the data URI). */
    private fun alarmIntent(context: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, TrainingReminderReceiver::class.java)
            .setData(Uri.parse("gymtracker://reminder/$id"))
            .putExtra(EXTRA_ID, id),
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

/** Fires at a reminder time (registered in the manifest, not exported). */
class TrainingReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(TrainingReminders.EXTRA_ID, -1)
        if (id >= 0) TrainingReminders.show(context, id)
    }
}

/** Alarms are lost on reboot and app updates: restore them. */
class TrainingReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            -> TrainingReminders.restore(context)
        }
    }
}
