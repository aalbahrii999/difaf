package app.difaf;

import android.animation.ValueAnimator;
import android.app.Activity;
import android.app.StatusBarManager;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.database.ContentObserver;
import android.graphics.Insets;
import android.graphics.drawable.Icon;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkRequest;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.view.HapticFeedbackConstants;
import android.view.View;
import android.view.WindowInsets;
import android.widget.ImageButton;
import android.widget.TextView;

import java.util.HashSet;
import java.util.Set;

public class MainActivity extends Activity {
    private final Handler main = new Handler(Looper.getMainLooper());
    private final Set<Network> wifiNetworks = new HashSet<>();
    private boolean cable;
    private View ring, tileCard;
    private ImageButton power;
    private TextView status, hint, wifiValue, cableValue;
    private ValueAnimator pulse;

    private final ContentObserver observer = new ContentObserver(main) {
        @Override public void onChange(boolean self) { refresh(); }
    };
    private final BroadcastReceiver usb = new BroadcastReceiver() {
        @Override public void onReceive(Context c, Intent i) { cable = i.getBooleanExtra("connected", false); refresh(); }
    };
    private final ConnectivityManager.NetworkCallback wifi = new ConnectivityManager.NetworkCallback() {
        @Override public void onAvailable(Network n) { wifiNetworks.add(n); refresh(); }
        @Override public void onLost(Network n) { wifiNetworks.remove(n); refresh(); }
    };

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.main);
        View root = findViewById(R.id.root);
        root.setOnApplyWindowInsetsListener((v, in) -> {
            Insets i = in.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            v.setPadding(i.left, i.top, i.right, i.bottom);
            return WindowInsets.CONSUMED;
        });
        ring = findViewById(R.id.ring);
        power = findViewById(R.id.power);
        status = findViewById(R.id.status);
        hint = findViewById(R.id.hint);
        wifiValue = findViewById(R.id.wifi);
        cableValue = findViewById(R.id.cable);
        tileCard = findViewById(R.id.tileCard);
        power.setOnClickListener(v -> {
            v.performHapticFeedback(HapticFeedbackConstants.CONFIRM);
            Wireless.set(this, !Wireless.isOn(this));
            refresh();
        });
        findViewById(R.id.addTile).setOnClickListener(v -> getSystemService(StatusBarManager.class).requestAddTileService(
                new ComponentName(this, MirrorTile.class), getString(R.string.app),
                Icon.createWithResource(this, R.drawable.tile), getMainExecutor(), r -> {
                    if (r == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED
                            || r == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED) {
                        prefs(this).edit().putBoolean("tile", true).apply();
                        refresh();
                    }
                }));
    }

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("app", MODE_PRIVATE); }

    @Override protected void onStart() {
        super.onStart();
        wifiNetworks.clear();
        getContentResolver().registerContentObserver(Settings.Global.getUriFor(Wireless.KEY), false, observer);
        registerReceiver(usb, new IntentFilter("android.hardware.usb.action.USB_STATE"), RECEIVER_EXPORTED);
        getSystemService(ConnectivityManager.class).registerNetworkCallback(new NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_WIFI).build(), wifi, main);
        refresh();
    }

    @Override protected void onStop() {
        super.onStop();
        getContentResolver().unregisterContentObserver(observer);
        unregisterReceiver(usb);
        getSystemService(ConnectivityManager.class).unregisterNetworkCallback(wifi);
        pulse(false);
    }

    private void refresh() {
        boolean allowed = Wireless.allowed(this), on = Wireless.isOn(this), net = !wifiNetworks.isEmpty();
        power.setActivated(on);
        power.setEnabled(allowed && (on || net));
        power.setImageTintList(getColorStateList(on ? R.color.on_power : R.color.sub));
        power.setContentDescription(getString(on ? R.string.power_off : R.string.power_on));
        pulse(on && net);

        if (on && !net && !cable) say(getString(R.string.no_wifi), getString(R.string.no_wifi_hint));
        else if (on && net) say(getString(R.string.ready), getString(R.string.ready_hint));
        else if (cable) say(getString(R.string.cable_in), getString(R.string.cable_hint));
        else if (!allowed) say(getString(R.string.no_grant), getString(R.string.no_grant_hint));
        else if (!net) say(getString(R.string.no_wifi), getString(R.string.no_wifi_hint));
        else say(getString(R.string.tap), getString(R.string.tap_hint));

        value(wifiValue, net, getString(R.string.net_yes), getString(R.string.net_no));
        value(cableValue, cable, getString(R.string.cable_yes), getString(R.string.cable_no));
        tileCard.setVisibility(prefs(this).getBoolean("tile", false) ? View.GONE : View.VISIBLE);
    }

    private void say(String title, String detail) {
        if (!title.contentEquals(status.getText())) status.setText(title);
        hint.setText(detail);
    }

    private void value(TextView v, boolean yes, String a, String b) {
        v.setText(yes ? a : b);
        v.setTextColor(getColor(yes ? R.color.good : R.color.sub));
    }

    private void pulse(boolean run) {
        if (run == (pulse != null)) return;
        if (!run) { pulse.cancel(); pulse = null; ring.setAlpha(0); return; }
        pulse = ValueAnimator.ofFloat(0, 1);
        pulse.setDuration(2000);
        pulse.setRepeatCount(ValueAnimator.INFINITE);
        pulse.addUpdateListener(a -> {
            float f = a.getAnimatedFraction();
            ring.setScaleX(1 + 0.4f * f);
            ring.setScaleY(1 + 0.4f * f);
            ring.setAlpha(0.35f * (1 - f));
        });
        pulse.start();
    }
}
