package javax.microedition.lcdui;

public class ImageItem extends Item {
	private Image image;
	private String altText;
	private final int appearance;

	public ImageItem(String label, Image image, int layout, String altText) { this(label, image, layout, altText, PLAIN); }
	public ImageItem(String label, Image image, int layout, String altText, int appearance) {
		this.appearance = appearance;
		this.altText = altText;
		setLabel(label);
		setLayout(layout);
		setImage(image);
	}
	public Image getImage() { return image; }
	public void setImage(Image image) {
		this.image = image == null ? null : Image.createImage(image); // a snapshot of mutable images
		changed();
	}
	public String getAltText() { return altText; }
	public void setAltText(String text) { altText = text; changed(); }
	public int getAppearanceMode() { return appearance; }

	@Override
	void describe(Json j) {
		j.put("kind", "image").put("look", appearance).put("text", altText);
		if (image != null) j.put("image", image.handle).put("w", image.getWidth()).put("h", image.getHeight());
	}
}
