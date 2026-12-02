package com.shatteredpixel.shatteredpixeldungeon.levels;

import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.watabou.utils.Point;

// A fixed map for the mechanics oracle: the flag arrays Ballistica, ShadowCaster and ConeAOE
// read, built from rows of characters, and the original Level's methods that they call
// (width, height, length, insideMap, cellToPoint, pointToCell, copied unchanged).
//
//   #  wall          solid, losBlocking
//   .  floor         passable
//   +  door          passable, losBlocking, solid
//   '  open door     passable
//   "  high grass    passable, losBlocking
//   B  bookshelf     solid, losBlocking
//   S  statue        solid
//   W  web           passable, solid
//   w  web on chasm  solid, avoid (Web.onUpdateCellFlags sets solid; a chasm is AVOID | PIT)
//   ~  chasm         avoid
//   ^  trap          passable, avoid
//   m  a character on floor
//   D  a character in a door
//   X  a character in a wall
public class Level {

	protected int width;
	protected int height;
	protected int length;

	public boolean[] passable;
	public boolean[] losBlocking;
	public boolean[] solid;
	public boolean[] avoid;

	public Level(String[] rows) {
		height = rows.length;
		width = rows[0].length();
		length = width * height;
		passable = new boolean[length];
		losBlocking = new boolean[length];
		solid = new boolean[length];
		avoid = new boolean[length];
		Actor.chars.clear();
		for (int y = 0; y < height; y++) {
			if (rows[y].length() != width) throw new IllegalArgumentException("row " + y);
			for (int x = 0; x < width; x++) {
				int i = x + y * width;
				char c = rows[y].charAt(x);
				switch (c) {
					case '#': solid[i] = losBlocking[i] = true; break;
					case '.': passable[i] = true; break;
					case '+': passable[i] = losBlocking[i] = solid[i] = true; break;
					case '\'': passable[i] = true; break;
					case '"': passable[i] = losBlocking[i] = true; break;
					case 'B': solid[i] = losBlocking[i] = true; break;
					case 'S': solid[i] = true; break;
					case 'W': passable[i] = solid[i] = true; break;
					case 'w': solid[i] = avoid[i] = true; break;
					case '~': avoid[i] = true; break;
					case '^': passable[i] = avoid[i] = true; break;
					case 'm': passable[i] = true; Actor.chars.add(i); break;
					case 'D': passable[i] = losBlocking[i] = solid[i] = true; Actor.chars.add(i); break;
					case 'X': solid[i] = losBlocking[i] = true; Actor.chars.add(i); break;
					default: throw new IllegalArgumentException("tile " + c);
				}
			}
		}
	}

	public int width() {
		return width;
	}

	public int height() {
		return height;
	}

	public int length() {
		return length;
	}

	public boolean insideMap( int tile ){
				//top and bottom row and beyond
		return !((tile < width || tile >= length - width) ||
				//left and right column
				(tile % width == 0 || tile % width == width-1));
	}

	public Point cellToPoint( int cell ){
		return new Point(cell % width(), cell / width());
	}

	public int pointToCell( Point p ){
		return p.x + p.y*width();
	}
}
