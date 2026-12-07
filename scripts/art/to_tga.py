"""Turns a rendered emblem PNG into a 64 x 64, 32-bit, uncompressed TGA for the game.

Usage: python3 scripts/art/to_tga.py [--white] <in.png> <out.tga>

--white forces every pixel's colour to pure white after resizing (only alpha is kept), for
textures the game tints; resampling would otherwise leave off-white colour on faint pixels.
"""
import sys

try:
	from PIL import Image
except ImportError:
	sys.exit("to_tga.py needs Pillow: python3 -m pip install Pillow")


def main():
	args = sys.argv[1:]
	white = "--white" in args
	args = [a for a in args if a != "--white"]
	if len(args) != 2:
		sys.exit("usage: to_tga.py [--white] <in.png> <out.tga>")
	image = Image.open(args[0]).convert("RGBA")
	width, height = image.size
	if width != height or width < 64:
		sys.exit("to_tga.py: input must be square and at least 64 px, got %d x %d" % (width, height))
	image = image.resize((64, 64), Image.LANCZOS)
	if white:
		alpha = image.getchannel("A")
		image = Image.merge("RGBA", (alpha.point(lambda _: 255),) * 3 + (alpha,))
	image.save(args[1])


if __name__ == "__main__":
	main()
