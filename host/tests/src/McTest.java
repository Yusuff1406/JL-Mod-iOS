import javax.microedition.lcdui.*;
import javax.microedition.lcdui.game.GameCanvas;
import javax.microedition.midlet.*;
import com.mascotcapsule.micro3d.v3.*;

public class McTest extends MIDlet {
	protected void startApp() { Display.getDisplay(this).setCurrent(new Micro3DTestCanvas()); }
	protected void pauseApp() {}
	protected void destroyApp(boolean u) {}
}

class Micro3DTestCanvas extends GameCanvas implements Runnable {
    private volatile boolean running = false;
    private Thread thread;
    private int angle = 0;
    private String status = "Initializing...";
    private boolean hasError = false;

    Micro3DTestCanvas() { super(false); }

    // Cube vertices (8 corners, fixed-point: 1.0 = 4096)
    private static final int S = 100; // half-size
    private static final int[][] CUBE_VERTS = {
        {-S, -S, -S}, { S, -S, -S}, { S,  S, -S}, {-S,  S, -S}, // back face
        {-S, -S,  S}, { S, -S,  S}, { S,  S,  S}, {-S,  S,  S}, // front face
    };

    // 12 triangles (2 per face), indices into CUBE_VERTS
    private static final int[][] CUBE_TRIS = {
        // front
        {4,5,6}, {4,6,7},
        // back
        {1,0,3}, {1,3,2},
        // left
        {0,4,7}, {0,7,3},
        // right
        {5,1,2}, {5,2,6},
        // top
        {7,6,2}, {7,2,3},
        // bottom
        {0,1,5}, {0,5,4},
    };

    // One color per face (2 triangles share same color)
    private static final int[] FACE_COLORS = {
        0xFF0000, 0xFF0000, // front = red
        0x00FF00, 0x00FF00, // back = green
        0x0000FF, 0x0000FF, // left = blue
        0xFFFF00, 0xFFFF00, // right = yellow
        0xFF00FF, 0xFF00FF, // top = magenta
        0x00FFFF, 0x00FFFF, // bottom = cyan
    };

    protected void showNotify() {
        if (!running) {
            running = true;
            thread = new Thread(this);
            thread.start();
        }
    }

    protected void hideNotify() {
        running = false;
    }

    void stop() { running = false; }

    public void run() {
        System.out.println("[Micro3D Test] Thread started");

        Graphics3D g3d = new Graphics3D();
        FigureLayout layout = new FigureLayout();
        Effect3D effect = new Effect3D();

        // Setup parallel projection (simple, no perspective distortion)
        layout.setScale(4096, 4096);
        layout.setCenter(0, 0);

        while (running) {
            try {
                Graphics g = getGraphics();
                int w = getWidth(), h = getHeight();

                // Clear background
                g.setColor(0x102040);
                g.fillRect(0, 0, w, h);

                // Bind 3D context
                g3d.bind(g);

                // Update rotation
                angle = (angle + 3) % 4096;

                // Build rotated vertices
                int[] rotated = rotateVertices(angle);

                // Render 12 triangles (one renderPrimitives call per triangle for simplicity)
                layout.setCenter(w / 2, h / 2);

                for (int i = 0; i < 12; i++) {
                    int[] tri = CUBE_TRIS[i];
                    int[] verts = new int[9]; // 3 vertices * 3 coords
                    for (int v = 0; v < 3; v++) {
                        int idx = tri[v] * 3;
                        verts[v * 3]     = rotated[idx];
                        verts[v * 3 + 1] = rotated[idx + 1];
                        verts[v * 3 + 2] = rotated[idx + 2];
                    }
                    int[] normals = new int[0];
                    int[] texCoords = new int[0];
                    int[] colors = new int[]{FACE_COLORS[i]};

                    int command = Graphics3D.PRIMITVE_TRIANGLES
                                | Graphics3D.PDATA_COLOR_PER_COMMAND;
                    try {
                        g3d.renderPrimitives(null, 0, 0, layout, effect,
                            command, 1, verts, normals, texCoords, colors);
                    } catch (Exception e) {
                        if (!hasError) {
                            System.err.println("[Micro3D Test] renderPrimitives error: " + e);
                            hasError = true;
                            status = "Error: " + e.getClass().getName();
                        }
                    }
                }

                // Flush and release
                try {
                    g3d.flush();
                } catch (Exception e) {
                    if (!hasError) {
                        System.err.println("[Micro3D Test] flush error: " + e);
                        hasError = true;
                        status = "Flush error: " + e.getClass().getName();
                    }
                }
                try {
                    g3d.release(g);
                } catch (Exception e) {
                    if (!hasError) {
                        System.err.println("[Micro3D Test] release error: " + e);
                        hasError = true;
                        status = "Release error: " + e.getClass().getName();
                    }
                }

                if (!hasError) {
                    status = "Rotating cube (" + angle + ")";
                }

                // Draw text overlay
                g.setColor(0xFFFFFF);
                g.setFont(Font.getFont(Font.FACE_SYSTEM, Font.STYLE_BOLD, Font.SIZE_MEDIUM));
                g.drawString("MascotCapsule 3D", w / 2, 5, Graphics.HCENTER | Graphics.TOP);
                g.setFont(Font.getFont(Font.FACE_SYSTEM, Font.STYLE_PLAIN, Font.SIZE_SMALL));
                g.setColor(hasError ? 0xFF4040 : 0xAAFFAA);
                g.drawString(status, w / 2, 25, Graphics.HCENTER | Graphics.TOP);
                g.setColor(0x808080);
                g.drawString("12 triangles, color per command", w / 2, h - 5,
                    Graphics.HCENTER | Graphics.BOTTOM);

                flushGraphics();

            } catch (Exception e) {
                System.err.println("[Micro3D Test] frame error: " + e);
                e.printStackTrace();
                status = "Frame error: " + e.getMessage();
                hasError = true;
            }

            try { Thread.sleep(33); } catch (InterruptedException e) { break; }
        }
        System.out.println("[Micro3D Test] Thread stopped");
    }

    /**
     * Rotate all cube vertices around Y then X axis.
     * Uses fixed-point math (4096 = 1.0 for trig).
     */
    private int[] rotateVertices(int angle) {
        double radY = angle * Math.PI * 2.0 / 4096.0;
        double radX = angle * Math.PI / 4096.0; // half-speed X rotation
        double cosY = Math.cos(radY), sinY = Math.sin(radY);
        double cosX = Math.cos(radX), sinX = Math.sin(radX);

        int[] result = new int[8 * 3];
        for (int i = 0; i < 8; i++) {
            int x = CUBE_VERTS[i][0];
            int y = CUBE_VERTS[i][1];
            int z = CUBE_VERTS[i][2];

            // Rotate around Y axis
            double rx = x * cosY + z * sinY;
            double rz = -x * sinY + z * cosY;

            // Rotate around X axis
            double ry = y * cosX - rz * sinX;
            double rz2 = y * sinX + rz * cosX;

            result[i * 3]     = (int) rx;
            result[i * 3 + 1] = (int) ry;
            result[i * 3 + 2] = (int) rz2;
        }
        return result;
    }

    public void paint(Graphics g) {
        // Rendering done in run() thread via getGraphics()
    }
}
