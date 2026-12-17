package de.alexander.gym_tracker

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gym_tracker/app_icon")
            .setMethodCallHandler { call, result ->
                if (call.method == "setIcon") {
                    val icon = call.argument<String>("icon")
                    val all = call.argument<List<String>>("all")
                    if (icon == null || all == null || icon !in all) {
                        result.error("bad_args", "unknown icon $icon", null)
                    } else {
                        setLauncherIcon(icon, all)
                        result.success(null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    /**
     * Each icon is an <activity-alias> ".Icon<Name>" in the manifest; only
     * DEFAULT_ICON is enabled there. Enable the wanted alias first, then
     * disable the others, so there is always one launcher entry.
     */
    private fun setLauncherIcon(icon: String, all: List<String>) {
        val pm = packageManager
        fun component(name: String) = ComponentName(
            packageName,
            "$packageName.Icon" + name.replaceFirstChar { it.uppercase() },
        )
        fun isEnabled(name: String): Boolean =
            when (pm.getComponentEnabledSetting(component(name))) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> name == DEFAULT_ICON
                else -> false
            }
        fun set(name: String, enabled: Boolean) {
            if (isEnabled(name) == enabled) return
            pm.setComponentEnabledSetting(
                component(name),
                if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
        set(icon, true)
        for (name in all) {
            if (name != icon) set(name, false)
        }
    }

    companion object {
        /** Must match AppIconStyle.defaultStyle and the manifest. */
        const val DEFAULT_ICON = "progress"
    }
}
