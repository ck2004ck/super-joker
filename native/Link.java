package net.nightdeal;

import android.app.Activity;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageInfo;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import java.io.File;
import java.io.FileInputStream;
import java.io.OutputStream;
import java.util.UUID;
import android.net.wifi.WifiManager;
import android.content.Context;

public final class Link {
    private static WifiManager.MulticastLock discoveryLock;
    public static synchronized void wifiDiscovery(Activity activity, boolean enabled){
        try{
            if(!enabled){
                if(discoveryLock!=null && discoveryLock.isHeld())discoveryLock.release();
                discoveryLock=null;
                return;
            }
            if(discoveryLock!=null && discoveryLock.isHeld())return;
            WifiManager wifi=(WifiManager)activity.getApplicationContext().getSystemService(Context.WIFI_SERVICE);
            if(wifi==null)return;
            discoveryLock=wifi.createMulticastLock("SuperJoker:discovery");
            discoveryLock.setReferenceCounted(false);
            discoveryLock.acquire();
        }catch(SecurityException ignored){discoveryLock=null;}
    }

    private static volatile String state = "";
    public static String updateStatus() { return state; }

    public static boolean installUpdate(Activity activity, String filename, String version) {
        if ("writing".equals(state) || "confirm".equals(state)) return false;
        try {
            if (Build.VERSION.SDK_INT >= 26 && !activity.getPackageManager().canRequestPackageInstalls()) {
                state = "permission";
                activity.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:" + activity.getPackageName())));
                return true;
            }
            File apk = new File(filename).getCanonicalFile();
            if (!apk.getPath().startsWith(activity.getFilesDir().getCanonicalPath()+File.separator)
                    || !apk.getName().equals("new.apk")) return false;
            state = "writing";
            new Thread(() -> submit(activity, apk, version), "SuperJoker-install").start();
            return true;
        } catch (Exception ex) { state = "failed"; return false; }
    }

    private static void submit(Activity activity, File apk, String version) {
        PackageInstaller installer = activity.getPackageManager().getPackageInstaller();
        String action = activity.getPackageName() + ".UPDATE." + UUID.randomUUID();
        int id = -1;
        BroadcastReceiver receiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent result) {
                if (!action.equals(result.getAction())) return;
                int status = result.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
                if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                    Intent confirm = result.getParcelableExtra(Intent.EXTRA_INTENT);
                    try {
                        if (confirm != null) {
                            activity.startActivity(confirm);
                            state = "confirm";
                            return;
                        }
                    } catch (RuntimeException ignored) {}
                }
                context.getApplicationContext().unregisterReceiver(this);
                state = status == PackageInstaller.STATUS_SUCCESS ? "done" : "failed";
            }
        };
        Context context = activity.getApplicationContext();
        try {
            PackageInfo info = activity.getPackageManager().getPackageArchiveInfo(apk.getPath(), 0);
            if (info == null || !activity.getPackageName().equals(info.packageName)
                    || !version.equals(info.versionName)) throw new IllegalArgumentException();
            PackageInstaller.SessionParams params = new PackageInstaller.SessionParams(
                    PackageInstaller.SessionParams.MODE_FULL_INSTALL);
            params.setAppPackageName(activity.getPackageName());
            if (Build.VERSION.SDK_INT >= 31)
                params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED);
            id = installer.createSession(params);
            try (PackageInstaller.Session session = installer.openSession(id)) {
                try (FileInputStream input = new FileInputStream(apk);
                     OutputStream output = session.openWrite("base.apk", 0, apk.length())) {
                    byte[] block = new byte[65536];
                    for (int n; (n = input.read(block)) > 0;) output.write(block, 0, n);
                    session.fsync(output);
                }
                if (Build.VERSION.SDK_INT >= 33)
                    context.registerReceiver(receiver, new IntentFilter(action), Context.RECEIVER_NOT_EXPORTED);
                else context.registerReceiver(receiver, new IntentFilter(action));
                PendingIntent callback = PendingIntent.getBroadcast(context, id,
                        new Intent(action).setPackage(activity.getPackageName()),
                        Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0);
                session.commit(callback.getIntentSender());
            }
        } catch (Exception ex) {
            try { context.unregisterReceiver(receiver); } catch (IllegalArgumentException ignored) {}
            if (id >= 0) try { installer.abandonSession(id); } catch (RuntimeException ignored) {}
            state = "failed";
        }
    }
}
