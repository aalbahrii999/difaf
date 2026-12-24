package app.difaf;

import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.provider.OpenableColumns;
import android.webkit.MimeTypeMap;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

/** Files waiting for the Mac, which collects them over adb and then deletes them. */
final class Outbox {
    static File dir(Context c) { return make(c, "outbox"); }
    private static File temp(Context c) { return make(c, "incoming"); }
    /** The Mac touches this file every second while it is connected. */
    static boolean macConnected(Context c) {
        return System.currentTimeMillis() - new File(c.getExternalFilesDir(null), "alive").lastModified() < 12_000;
    }

    private static File make(Context c, String name) {
        File f = new File(c.getExternalFilesDir(null), name);
        f.mkdirs();
        return f;
    }

    static void add(Context c, Uri uri) throws IOException {
        File part = File.createTempFile("part", null, temp(c));
        try (InputStream in = c.getContentResolver().openInputStream(uri); OutputStream out = new FileOutputStream(part)) {
            if (in == null) throw new IOException("no data");
            in.transferTo(out);
        } catch (IOException | RuntimeException e) {
            part.delete();
            throw e;
        }
        synchronized (Outbox.class) {
            // Moved in only when complete, so the Mac never sees half a file.
            if (!part.renameTo(free(dir(c), name(c, uri)))) throw new IOException("rename failed");
        }
    }

    private static File free(File dir, String name) {
        int dot = name.lastIndexOf('.');
        String base = dot > 0 ? name.substring(0, dot) : name, ext = dot > 0 ? name.substring(dot) : "";
        File f = new File(dir, name);
        for (int i = 2; f.exists(); i++) f = new File(dir, base + " " + i + ext);
        return f;
    }

    static String name(Context c, Uri uri) {
        String n = null;
        try (Cursor q = c.getContentResolver().query(uri, new String[]{OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (q != null && q.moveToFirst()) n = q.getString(0);
        } catch (RuntimeException ignored) { }
        if (n == null) n = uri.getLastPathSegment();
        n = n == null ? "" : n.replaceAll("[\\p{Cntrl}/\\\\'\"`$:*?<>|]", "_").replaceAll("^[.\\s-]+", "").trim();
        if (n.isEmpty()) n = c.getString(R.string.file);
        if (n.indexOf('.') < 0) {
            String ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(c.getContentResolver().getType(uri));
            if (ext != null) n += "." + ext;
        }
        return n.length() > 80 ? n.substring(0, 40) + n.substring(n.length() - 40) : n;
    }
}
