package net.nightdeal;

import android.app.Activity;
import android.app.Dialog;
import android.content.pm.PackageManager;
import android.hardware.Camera;
import android.graphics.ImageFormat;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.Button;
import com.google.zxing.BinaryBitmap;
import com.google.zxing.PlanarYUVLuminanceSource;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.qrcode.QRCodeReader;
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
    private static volatile String background = "";
    public static String backgroundStatus() { return background; }

    // A one-item document grant works with scoped storage and cloud providers.
    // Never ask for access to the rest of the user's photos or a real file path.
    public static void pickBackground(Activity activity) {
        if ("pending".equals(background)) return;
        background = "pending";
        activity.runOnUiThread(() -> {
            try {
                activity.getFragmentManager().beginTransaction()
                        .add(new BackgroundPicker(), "superjoker-photo").commit();
            } catch (RuntimeException ex) { background = "error"; }
        });
    }

    public static final class BackgroundPicker extends android.app.Fragment {
        @Override public void onCreate(android.os.Bundle state) {
            super.onCreate(state);
            if (state != null) return;
            try {
                Intent pick = new Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE).setType("image/*");
                startActivityForResult(pick, 1);
            } catch (RuntimeException ex) {
                background = "error";
                detachPicker();
            }
        }

        private void detachPicker() {
            if (getFragmentManager() != null)
                getFragmentManager().beginTransaction().remove(this).commitAllowingStateLoss();
        }

        @Override public void onActivityResult(int request, int code, Intent data) {
            if (request != 1) return;
            Context app = getActivity().getApplicationContext();
            Uri uri = data == null ? null : data.getData();
            detachPicker();
            if (code != Activity.RESULT_OK || uri == null) { background = "cancel"; return; }
            if (!"content".equals(uri.getScheme())) { background = "error"; return; }
            new Thread(() -> {
                File temp = new File(app.getCacheDir(), "sj-image.jpg");
                android.graphics.Bitmap image = null;
                try {
                    android.content.ContentResolver resolver = app.getContentResolver();
                    if (Build.VERSION.SDK_INT >= 28) {
                        image = android.graphics.ImageDecoder.decodeBitmap(
                            android.graphics.ImageDecoder.createSource(resolver, uri),
                            (decoder, info, source) -> {
                                decoder.setAllocator(android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE);
                                int edge = Math.max(info.getSize().getWidth(), info.getSize().getHeight());
                                if (edge > 2048) decoder.setTargetSampleSize((edge + 2047) / 2048);
                            });
                    } else {
                        android.graphics.BitmapFactory.Options options = new android.graphics.BitmapFactory.Options();
                        options.inJustDecodeBounds = true;
                        try (java.io.InputStream in = resolver.openInputStream(uri)) {
                            android.graphics.BitmapFactory.decodeStream(in, null, options);
                        }
                        options.inJustDecodeBounds = false;
                        options.inSampleSize = 1;
                        while (Math.max(options.outWidth, options.outHeight) / options.inSampleSize > 2048)
                            options.inSampleSize *= 2;
                        try (java.io.InputStream in = resolver.openInputStream(uri)) {
                            image = android.graphics.BitmapFactory.decodeStream(in, null, options);
                        }
                    }
                    try (OutputStream out = new java.io.FileOutputStream(temp)) {
                        if (image == null || !image.compress(android.graphics.Bitmap.CompressFormat.JPEG, 94, out))
                            throw new java.io.IOException("Image decode failed");
                    }
                    background = temp.getAbsolutePath();
                } catch (Exception | OutOfMemoryError ex) {
                    temp.delete();
                    background = "error";
                } finally {
                    if (image != null) image.recycle();
                }
            }, "SuperJoker-photo").start();
        }
    }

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

    // Camera frames stay in memory. QR contents are data, never Android intents.
    private static volatile String scan = "";
    public static String scanStatus() { return scan; }

    public static void scanRoom(Activity activity, boolean english) {
        if ("pending".equals(scan)) return;
        scan = "pending";
        activity.runOnUiThread(() -> {
            try {
                if (Build.VERSION.SDK_INT >= 23 && activity.checkSelfPermission(
                        "android.permission.CAMERA") != PackageManager.PERMISSION_GRANTED) {
                    activity.requestPermissions(new String[]{"android.permission.CAMERA"}, 7364);
                    scan = "denied";
                    return;
                }
                new Scanner(activity, english);
            } catch (RuntimeException ex) { scan = "error"; }
        });
    }

    @SuppressWarnings("deprecation")
    private static final class Scanner implements SurfaceHolder.Callback {
        private final Dialog window;
        private final SurfaceView preview;
        private Camera camera;
        private boolean closed;
        private String result = "cancel";

        Scanner(Activity activity, boolean english) {
            window = new Dialog(activity, android.R.style.Theme_Black_NoTitleBar_Fullscreen);
            FrameLayout layout = new FrameLayout(activity);
            preview = new SurfaceView(activity);
            layout.addView(preview);
            Button cancel = new Button(activity);
            cancel.setText(english ? "Scan room code   ×" : "请对准房间地址码   ×");
            cancel.setOnClickListener(v -> window.dismiss());
            layout.addView(cancel, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
            window.setContentView(layout);
            window.setOnDismissListener(d -> {
                closed = true;
                release();
                scan = result;
            });
            preview.getHolder().addCallback(this);
            window.show();
        }
        private void release() {
            Camera c = camera;
            camera = null;
            if (c != null) c.release();
        }
        private void fail() {
            result = "error";
            window.dismiss();
        }
        public void surfaceDestroyed(SurfaceHolder holder) {
            release();
            if (!closed && window.isShowing()) window.dismiss();
        }
        public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {}
        public void surfaceCreated(SurfaceHolder holder) {
            if (closed) return;
            try {
                camera = Camera.open();
                Camera.Parameters params = camera.getParameters();
                Camera.Size best = null;
                for (Camera.Size size : params.getSupportedPreviewSizes())
                    if (best == null || Math.abs(size.width - 1280) < Math.abs(best.width - 1280))
                        best = size;
                if (best != null) params.setPreviewSize(best.width, best.height);
                params.setPreviewFormat(ImageFormat.NV21);
                if (params.getSupportedFocusModes().contains(Camera.Parameters.FOCUS_MODE_CONTINUOUS_PICTURE))
                    params.setFocusMode(Camera.Parameters.FOCUS_MODE_CONTINUOUS_PICTURE);
                camera.setParameters(params);
                camera.setPreviewDisplay(holder);
                camera.startPreview();
                next();
            } catch (Exception e) { fail(); }
        }
        private void next() {
            if (closed || camera == null) return;
            try {
                Camera.Size size = camera.getParameters().getPreviewSize();
                camera.setOneShotPreviewCallback((bytes, source) -> {
                    if (source != camera || closed) return;
                    new Thread(() -> {
                        String text = decode(bytes, size.width, size.height);
                        preview.post(() -> {
                            if (closed || source != camera) return;
                            if (text == null) preview.postDelayed(this::next, 160);
                            else {
                                result = "qr:" + (text.length() <= 15 ? text : "");
                                window.dismiss();
                            }
                        });
                    }, "Room-QR").start();
                });
            } catch (RuntimeException e) { fail(); }
        }
    }

    static String decode(byte[] frame, int w, int h) {
        try {
            PlanarYUVLuminanceSource image = new PlanarYUVLuminanceSource(
                    frame, w, h, 0, 0, w, h, false);
            return new QRCodeReader().decode(new BinaryBitmap(new HybridBinarizer(image))).getText();
        } catch (Exception noCode) { return null; }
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
