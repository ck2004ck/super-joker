package net.nightdeal;

import android.app.Activity;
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
}
