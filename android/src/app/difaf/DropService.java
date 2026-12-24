package app.difaf;

import android.app.ActivityOptions;
import android.app.DownloadManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.graphics.PixelFormat;
import android.graphics.drawable.GradientDrawable;
import android.hardware.display.DisplayManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.Parcel;
import android.provider.Settings;
import android.text.TextUtils;
import android.util.Log;
import android.view.Display;
import android.view.DragEvent;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.LinearLayout;
import android.widget.TextView;

/** While the Mac shows a display: strips at its two sides that appear during a drag and take files for the Mac. */
public class DropService extends Service {
    private final Handler main = new Handler(Looper.getMainLooper());
    private final TextView[] strips = new TextView[2];
    private WindowManager wm;
    private int displayId = -1;
    private View card;
    private final Runnable hide = this::hideCard;
    private final Runnable watch = new Runnable() {
        @Override public void run() {
            boolean gone = getSystemService(DisplayManager.class).getDisplay(displayId) == null;
            if (gone || !Outbox.macConnected(DropService.this)) stopSelf(); else main.postDelayed(this, 5000);
        }
    };

    @Override public IBinder onBind(Intent i) { return null; }

    @Override public int onStartCommand(Intent i, int flags, int id) {
        NotificationManager nm = getSystemService(NotificationManager.class);
        nm.createNotificationChannel(new NotificationChannel("mac", getString(R.string.channel), NotificationManager.IMPORTANCE_MIN));
        startForeground(1, new Notification.Builder(this, "mac").setSmallIcon(R.drawable.tile)
                .setContentTitle(getString(R.string.linked)).build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE);
        Outbox.dir(this);
        int want = i == null ? 0 : i.getIntExtra("display", 0);
        if (want != displayId) { removeStrips(); displayId = want; addStrips(); }
        int arrived = i == null ? 0 : i.getIntExtra("arrived", 0);
        if (arrived > 0) announce(arrived, i.getStringExtra("name"));
        main.removeCallbacks(watch);
        main.postDelayed(watch, 15_000);
        return START_NOT_STICKY;
    }

    @Override public void onDestroy() { main.removeCallbacks(watch); removeStrips(); }

    private void addStrips() {
        Display d = getSystemService(DisplayManager.class).getDisplay(displayId);
        if (d == null || !Settings.canDrawOverlays(this)) return;
        Context c = createDisplayContext(d).createWindowContext(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, null);
        wm = c.getSystemService(WindowManager.class);
        for (int k = 0; k < 2; k++) {
            TextView v = new TextView(c);
            v.setGravity(Gravity.CENTER);
            v.setTextColor(0xFFFFFFFF);
            v.setTextSize(16);
            v.setBackgroundColor(0xE60B7A75);
            v.setAlpha(0);
            int side = k == 0 ? Gravity.LEFT : Gravity.RIGHT;
            v.setOnDragListener((view, e) -> onDrag(view, e, side));
            wm.addView(v, params(side, false));
            strips[k] = v;
        }
    }

    /** One pixel until something is being dragged, so it never gets in the way. */
    private WindowManager.LayoutParams params(int side, boolean open) {
        int w = open ? (int) (88 * wm.getMaximumWindowMetrics().getDensity()) : 1;
        WindowManager.LayoutParams p = new WindowManager.LayoutParams(w, open ? WindowManager.LayoutParams.MATCH_PARENT : 1,
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL
                        | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS, PixelFormat.TRANSLUCENT);
        p.gravity = side | Gravity.CENTER_VERTICAL;
        p.setTitle("Difaf drop");
        return p;
    }

    private boolean onDrag(View v, DragEvent e, int side) {
        TextView t = (TextView) v;
        switch (e.getAction()) {
            case DragEvent.ACTION_DRAG_STARTED:
                // A dragged .txt file looks like dragged text until it is dropped, so every drag is welcome here.
                if (!Outbox.macConnected(this)) return false;
                t.setText(getString(R.string.drop_here));
                t.setAlpha(0.75f);
                wm.updateViewLayout(t, params(side, true));
                return true;
            case DragEvent.ACTION_DRAG_ENTERED: t.setAlpha(1); return true;
            case DragEvent.ACTION_DRAG_EXITED: t.setAlpha(0.75f); return true;
            case DragEvent.ACTION_DROP: return take(e);
            case DragEvent.ACTION_DRAG_ENDED:
                t.setAlpha(0);
                t.setText("");
                wm.updateViewLayout(t, params(side, false));
                return true;
            default: return true;
        }
    }

    private boolean take(DragEvent e) {
        Parcel p = Parcel.obtain();   // the event is recycled after this call, so keep a copy
        try {
            e.writeToParcel(p, 0);
            p.setDataPosition(0);
            SendActivity.dropped = DragEvent.CREATOR.createFromParcel(p);
        } finally { p.recycle(); }
        try {
            startActivity(new Intent("drop").setClass(this, SendActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_MULTIPLE_TASK),
                    ActivityOptions.makeBasic().setLaunchDisplayId(displayId).toBundle());
            return true;
        } catch (RuntimeException x) { Log.w("Difaf", "drop failed", x); return false; }
    }

    /** A card on the display being watched: files dropped from the Mac would otherwise arrive unnoticed. */
    private void announce(int count, String name) {
        if (wm == null || strips[0] == null) return;
        hideCard();
        Context c = strips[0].getContext();
        float dp = c.getResources().getDisplayMetrics().density;
        LinearLayout row = new LinearLayout(c);
        row.setLayoutDirection(View.LAYOUT_DIRECTION_LOCALE);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding((int) (20 * dp), (int) (10 * dp), (int) (10 * dp), (int) (10 * dp));
        GradientDrawable bg = new GradientDrawable();
        bg.setColor(0xFF1C2030);
        bg.setCornerRadius(28 * dp);
        row.setBackground(bg);
        TextView t = new TextView(c);
        t.setText(count > 1 ? getString(R.string.arrived_many, count) : getString(R.string.arrived_one, name));
        t.setTextColor(0xFFF1F3FA);
        t.setTextSize(15);
        t.setMaxWidth((int) (230 * dp));
        t.setMaxLines(2);
        t.setEllipsize(TextUtils.TruncateAt.MIDDLE);
        TextView open = new TextView(c);
        open.setText(getString(R.string.open_folder));
        open.setTextColor(0xFFFFFFFF);
        open.setTextSize(15);
        open.setGravity(Gravity.CENTER);
        open.setMinHeight((int) (44 * dp));
        open.setPadding((int) (18 * dp), 0, (int) (18 * dp), 0);
        GradientDrawable pill = new GradientDrawable();
        pill.setColor(0xFF0B7A75);
        pill.setCornerRadius(22 * dp);
        open.setBackground(pill);
        open.setOnClickListener(v -> { hideCard(); openFolder(); });
        LinearLayout.LayoutParams gap = new LinearLayout.LayoutParams(-2, -2);
        gap.setMarginStart((int) (16 * dp));
        row.addView(t);
        row.addView(open, gap);
        WindowManager.LayoutParams p = new WindowManager.LayoutParams(-2, -2, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT);
        p.gravity = Gravity.TOP | Gravity.CENTER_HORIZONTAL;
        p.y = (int) (24 * dp);
        p.setTitle("Difaf card");
        wm.addView(row, p);
        card = row;
        main.postDelayed(hide, 9000);
    }

    private void openFolder() {
        Bundle where = ActivityOptions.makeBasic().setLaunchDisplayId(displayId).toBundle();
        try {
            startActivity(new Intent("samsung.myfiles.intent.action.LAUNCH_MY_FILES")
                    .putExtra("samsung.myfiles.intent.extra.START_PATH", "/storage/emulated/0/Download/Mac")
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), where);
        } catch (RuntimeException x) {
            Log.w("Difaf", "my files", x);
            startActivity(new Intent(DownloadManager.ACTION_VIEW_DOWNLOADS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), where);
        }
    }

    private void hideCard() {
        main.removeCallbacks(hide);
        if (card != null) try { wm.removeViewImmediate(card); } catch (RuntimeException ignored) { }
        card = null;
    }

    private void removeStrips() {
        hideCard();
        for (int k = 0; k < 2; k++) {
            if (strips[k] != null) try { wm.removeViewImmediate(strips[k]); } catch (RuntimeException ignored) { }
            strips[k] = null;
        }
    }
}
