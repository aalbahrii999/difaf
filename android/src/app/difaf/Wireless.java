package app.difaf;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.provider.Settings;

/** Android's own wireless-debugging switch. */
final class Wireless {
    static final String KEY = "adb_wifi_enabled";

    static boolean allowed(Context c) {
        return c.checkSelfPermission(Manifest.permission.WRITE_SECURE_SETTINGS) == PackageManager.PERMISSION_GRANTED;
    }

    static boolean isOn(Context c) {
        return Settings.Global.getInt(c.getContentResolver(), KEY, 0) == 1;
    }

    static void set(Context c, boolean on) {
        Settings.Global.putInt(c.getContentResolver(), KEY, on ? 1 : 0);
        if (on) AutoOff.schedule(c); else AutoOff.cancel(c);
    }
}
