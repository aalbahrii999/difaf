package app.difaf;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.SystemClock;

/** Wireless debugging that this app switched on is switched off again once no Mac is using it. */
public class AutoOff extends BroadcastReceiver {
    private static final long CHECK = 10 * 60_000;

    static void schedule(Context c) {
        c.getSystemService(AlarmManager.class).setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP,
                SystemClock.elapsedRealtime() + CHECK, pending(c));
    }

    static void cancel(Context c) { c.getSystemService(AlarmManager.class).cancel(pending(c)); }

    private static PendingIntent pending(Context c) {
        return PendingIntent.getBroadcast(c, 0, new Intent(c, AutoOff.class), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }

    @Override public void onReceive(Context c, Intent i) {
        if (!Wireless.allowed(c) || !Wireless.isOn(c)) return;
        if (Outbox.macConnected(c)) schedule(c); else Wireless.set(c, false);
    }
}
