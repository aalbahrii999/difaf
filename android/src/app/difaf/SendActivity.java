package app.difaf;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.view.DragEvent;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/** "Send to Mac" in the share sheet, and the receiver of files dropped on {@link DropService}'s strip. */
public class SendActivity extends Activity {
    static DragEvent dropped;   // handed over inside this process: only an activity may claim a drop's permissions

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Set<Uri> uris = new LinkedHashSet<>();
        Intent i = getIntent();
        DragEvent drop = dropped;
        boolean byHand = false;
        if ("drop".equals(i.getAction()) && drop != null) {
            dropped = null;
            byHand = true;
            requestDragAndDropPermissions(drop);
            collect(drop.getClipData(), uris);
        } else if (Intent.ACTION_SEND.equals(i.getAction())) {
            Uri u = i.getParcelableExtra(Intent.EXTRA_STREAM, Uri.class);
            if (u != null) uris.add(u); else collect(i.getClipData(), uris);
        } else if (Intent.ACTION_SEND_MULTIPLE.equals(i.getAction())) {
            ArrayList<Uri> l = i.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri.class);
            if (l != null) uris.addAll(l); else collect(i.getClipData(), uris);
        }
        // Only content other apps hand over: a file:// address could point back at this app's own data.
        uris.removeIf(u -> !"content".equals(u.getScheme()));
        if (uris.isEmpty()) { done(getString(R.string.no_file)); return; }
        List<Uri> all = new ArrayList<>(uris);
        // Any app can open this screen with a file of its choosing, so nothing leaves without a tap here.
        if (byHand) { send(all); return; }
        new AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
                .setTitle(getString(R.string.send_ask))
                .setMessage(all.size() == 1 ? Outbox.name(this, all.get(0)) : getString(R.string.file_count, all.size()))
                .setPositiveButton(getString(R.string.send_ok), (d, w) -> send(all))
                .setNegativeButton(getString(R.string.cancel), (d, w) -> finish())
                .setOnCancelListener(d -> finish()).show();
    }

    private void send(List<Uri> all) {
        if (all.size() > 3) Toast.makeText(this, getString(R.string.preparing), Toast.LENGTH_SHORT).show();
        new Thread(() -> {
            int failed = 0;
            for (Uri u : all) try { Outbox.add(this, u); } catch (Exception e) { failed++; Log.w("Difaf", "send failed", e); }
            String text = failed == all.size() ? getString(R.string.send_failed)
                    : failed > 0 ? getString(R.string.send_some, failed, all.size())
                    : Outbox.macConnected(this) ? getString(R.string.moving) : getString(R.string.later);
            runOnUiThread(() -> done(text));
        }).start();
    }

    private static void collect(ClipData c, Set<Uri> out) {
        for (int k = 0; c != null && k < c.getItemCount(); k++) if (c.getItemAt(k).getUri() != null) out.add(c.getItemAt(k).getUri());
    }

    private void done(String text) {
        Toast.makeText(getApplicationContext(), text, Toast.LENGTH_LONG).show();
        finish();
    }
}
