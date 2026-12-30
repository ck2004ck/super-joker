package net.nightdeal;

import java.io.File;
import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;

public class QrCheck {
    public static void main(String[] args) throws Exception {
        for (String ip : new String[]{"10.1.2.3","192.168.255.254","172.16.1.101"}) {
            BufferedImage image = ImageIO.read(new File("build/qrcheck/"+ip+".png"));
            int w=image.getWidth(), h=image.getHeight();
            byte[] y=new byte[w*h];
            for (int i=0; i<y.length; i++) y[i]=(byte)image.getRGB(i%w,i/w);
            if (!ip.equals(Link.decode(y,w,h))) throw new AssertionError(ip);
        }
        System.out.println("PASS Godot room QR to Android offline decoder");
    }
}
