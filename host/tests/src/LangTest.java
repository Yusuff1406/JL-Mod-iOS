import javax.microedition.midlet.*;
public class LangTest extends MIDlet {
	protected void startApp() {
		System.out.println("## " + System.getProperty("microedition.locale") + " " + System.getProperty("user.language") + " " + System.getProperty("user.region"));
	}
	protected void pauseApp() {}
	protected void destroyApp(boolean u) {}
}
