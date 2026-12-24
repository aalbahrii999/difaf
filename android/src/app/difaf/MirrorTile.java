package app.difaf;

import android.database.ContentObserver;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;
import android.widget.Toast;

public class MirrorTile extends TileService {
    private final ContentObserver observer = new ContentObserver(new Handler(Looper.getMainLooper())) {
        @Override public void onChange(boolean self) { refresh(); }
    };

    @Override public void onTileAdded() { MainActivity.prefs(this).edit().putBoolean("tile", true).apply(); }

    @Override public void onTileRemoved() { MainActivity.prefs(this).edit().putBoolean("tile", false).apply(); }

    @Override public void onStartListening() {
        MainActivity.prefs(this).edit().putBoolean("tile", true).apply();
        getContentResolver().registerContentObserver(Settings.Global.getUriFor(Wireless.KEY), false, observer);
        refresh();
    }

    @Override public void onStopListening() { getContentResolver().unregisterContentObserver(observer); }

    @Override public void onClick() {
        // Never open the connection from a locked phone.
        if (isLocked()) unlockAndRun(this::toggle); else toggle();
    }

    private void toggle() {
        if (!Wireless.allowed(this)) {
            Toast.makeText(this, getString(R.string.tile_grant), Toast.LENGTH_LONG).show();
            return;
        }
        Wireless.set(this, !Wireless.isOn(this));
        refresh();
    }

    private void refresh() {
        Tile t = getQsTile();
        if (t == null) return;
        boolean on = Wireless.isOn(this);
        t.setState(on ? Tile.STATE_ACTIVE : Tile.STATE_INACTIVE);
        t.setSubtitle(on ? getString(R.string.tile_on) : getString(R.string.tile_off));
        t.updateTile();
    }
}
