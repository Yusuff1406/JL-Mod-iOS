package javax.microedition.lcdui;

/** High-level screens are drawn by the application shell from their description. */
public abstract class Screen extends Displayable {
	/** User input, already on the event thread. Kinds are the JL_EV_* numbers of jl_core.h. */
	abstract void input(int kind, int a, int b, String text);
}
