package net.nightdeal;

import android.bluetooth.*;
import android.app.Activity;
import android.net.wifi.WifiManager;
import android.content.Context;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;

public final class Link {
    private static final UUID SERVICE=UUID.fromString("a439caee-d1d5-4379-a75d-b057a3d834cd");
    private static final AtomicInteger serial=new AtomicInteger();
    private static final ConcurrentHashMap<Integer,BluetoothSocket> clients=new ConcurrentHashMap<>();
    private static final BlockingQueue<String> events=new LinkedBlockingQueue<>(512);
    private static final ExecutorService sender=Executors.newSingleThreadExecutor();
    private static volatile BluetoothServerSocket server;
    private static volatile int epoch=0;
    private static volatile BluetoothSocket pending;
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
    public static String nextLine(){
        String s=events.poll();
        return s==null?"":s;
    }
    public static String paired(){
        StringBuilder s=new StringBuilder();
        try{
            BluetoothAdapter a=BluetoothAdapter.getDefaultAdapter();
            if(a==null||!a.isEnabled())return "";
            for(BluetoothDevice d:a.getBondedDevices()){
                s.append(d.getAddress()).append(" ").append(String.valueOf(d.getName()).replace('\n',' ')).append('\n');
            }
        }catch(Exception ignored){}
        return s.toString();
    }
    private static void shut(Closeable c){
        if(c!=null)try{c.close();}catch(Exception ignored){}
    }
    public static synchronized void halt(){
        ++epoch;
        shut(server);
        server=null;
        shut(pending);
        pending=null;
        for(BluetoothSocket c:clients.values())shut(c);
        clients.clear();
        events.clear();
    }
    public static boolean hostGame(){
        halt();
        final int session=epoch;
        try{
            BluetoothAdapter a=BluetoothAdapter.getDefaultAdapter();
            if(a==null||!a.isEnabled())return false;
            final BluetoothServerSocket listener=a.listenUsingRfcommWithServiceRecord("SuperHoldem",SERVICE);
            server=listener;
            new Thread(()->{
                try{
                    while(session==epoch){
                        BluetoothSocket sock=listener.accept();
                        if(clients.size()>=8)shut(sock);
                        else watch(serial.incrementAndGet(),sock,session);
                    }
                }catch(Exception e){if(session==epoch)events.offer("0|FAIL");}
            }).start();
            return true;
        }catch(Exception e){return false;}
    }
    public static boolean joinGame(String mac){
        halt();
        final int session=epoch;
        try{
            BluetoothAdapter a=BluetoothAdapter.getDefaultAdapter();
            if(a==null||!a.isEnabled())return false;
            final BluetoothSocket sock=a.getRemoteDevice(mac).createRfcommSocketToServiceRecord(SERVICE);
            pending=sock;
            new Thread(()->{
                try{
                    sock.connect();
                    watch(0,sock,session);
                }catch(Exception e){
                    shut(sock);
                    if(session==epoch)events.offer("0|FAIL");
                }
            }).start();
            return true;
        }catch(Exception e){return false;}
    }
    private static synchronized void watch(int id,BluetoothSocket sock,int session){
        if(session!=epoch){shut(sock);return;}
        clients.put(id,sock);
        events.offer(id+"|UP");
        new Thread(()->{
            try(Reader input=new BufferedReader(new InputStreamReader(sock.getInputStream(),"UTF-8"))){
                StringBuilder b=new StringBuilder();
                int c;
                while(session==epoch && (c=input.read())!=-1){
                    if(c=='\n'){
                        if(session!=epoch||!events.offer(id+"|"+b.toString()))break;
                        b.setLength(0);
                    }else if(b.length()>65536)break;
                    else b.append((char)c);
                }
            }catch(Exception ignored){}
            finally{
                shut(sock);
                if(clients.remove(id,sock)&&session==epoch)events.offer(id+"|DOWN");
            }
        }).start();
    }
    public static void disconnectOne(int id){shut(clients.get(id));}
    public static void sendLine(int id,String line){
        BluetoothSocket sock=clients.get(id);
        if(sock==null)return;
        sender.execute(()->{
            try{sock.getOutputStream().write(line.getBytes("UTF-8"));}
            catch(Exception e){shut(sock);}
        });
    }
}
