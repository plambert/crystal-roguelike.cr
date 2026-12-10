require "json"
require "../roguelike"

module Roguelike
  # An iron spike driven into a shut door.
  #
  # *side* points from the door toward the square the spike was driven from.
  # The door opens from that side, which pulls the spike. It stays shut to
  # anyone on the other side. *item* is the spike itself, so pulling it hands
  # back the same item that went in.
  record DoorSpike, side : Direction, item : Item do
    include JSON::Serializable
  end

  # One floor of the world.
  #
  # The world keeps a floor after the player leaves it. A floor keeps its
  # `#id` for as long as the world lasts.
  #
  # The id is what a run's randomness derives from. `rng.derive "worldgen",
  # floor.id` uses it. So the id has to be the floor's own name. A count of
  # how many floors exist would bring back an order dependency.
  #
  # A stored floor holds its terrain as text. One string per row. The same
  # characters a floor file uses. That form is compact. A person can read it.
  # `git diff` can show a change in it.
  #
  # No method here draws a floor. `Ui::FloorCells` puts a floor in front of a
  # `CellGrid`.
  class Floor
    # What this floor is called, for as long as the world lasts.
    getter id : String

    # Cells across.
    getter columns : Int32

    # Cells down.
    getter rows : Int32

    # What is lying on the floor, by square.
    #
    # A square with nothing on it holds no entry. The newest item is last, so
    # a character picking one thing up takes what was dropped last.
    getter litter : Hash(String, Array(Item))

    # Row-major. The index of *x*, *y* is `y * columns + x`.
    #
    # This getter is protected rather than private. `#==` compares two floors
    # through it. A private getter would force a copy of every square.
    protected getter tiles : Array(Tile)

    # Which squares glow on their own, and how brightly.
    #
    # A magically lit room is written this way. The light is part of the
    # floor rather than of anything standing on it, so it does not go out and
    # nothing carries it away.
    #
    # The key is `Floor.spot`, the same key `#litter` uses. A JSON object key
    # has to be a string.
    getter glow : Hash(String, Int32)

    # How much light every square of this floor has whatever else happens.
    #
    # Zero for a dungeon floor, which is dark until somebody brings a light.
    # A town at noon and a cavern with a hole in its roof are the other case,
    # and a spec that is not about light uses this to see the whole floor.
    getter ambient : Int32

    # :ditto:
    def ambient=(level : Int32) : Int32
      changed
      @ambient = level
    end

    # How many times this floor has been written to.
    #
    # `Game#sight` works a field of view and a lighting out of the walls, the
    # glow and the ambient level, and holds the answer while none of the
    # three has moved. This is what tells it they have.
    #
    # Writing a square's tile, its glow or the ambient level raises it.
    # Nothing else a floor holds reaches a field of view or the light on it.
    # A creature blocks neither, and a source of light is read from the
    # floor each time rather than from here. Moving a creature or an item
    # leaves it alone, so a field of view outlasts the creatures walking
    # through it.
    #
    # It is left out of the JSON and out of `#==`. Two floors that hold the
    # same squares are the same floor whatever each was written to on the way
    # there.
    @[JSON::Field(ignore: true)]
    getter version : Int32 = 0

    # What is fitted to each square: a sconce, and later a brazier or an
    # altar. A fixture is part of the room rather than loot, so it is here
    # rather than in `#litter`.
    #
    # The key is `Floor.spot`, the same key `#litter` uses.
    getter fixtures : Hash(String, Fixture)

    # What is standing on each square.
    #
    # The key is `Floor.spot`, so a square holds at most one creature and
    # finding what is on one costs nothing. A monster carries its own
    # position as well, and `#walk` is what keeps the two in step.
    getter monsters : Hash(String, Monster)

    # The bands the monsters on this floor belong to, by `Band#id`.
    getter bands : Hash(String, Band)

    # The spikes driven into shut doors, by `Floor.spot`.
    getter spikes : Hash(String, DoorSpike) = {} of String => DoorSpike

    # The hit points left in each damaged door, by `Floor.spot`. A door with
    # no entry is whole.
    getter battered : Hash(String, Int32) = {} of String => Int32

    # The hit points of a whole wooden door.
    #
    # A short sword rolls 1d6, three and a half on average, and breaks one
    # in about four swings. A dagger rolls 1d4 and takes about five. A long
    # sword or a spear rolls 1d8 and takes about three.
    WOODEN_DOOR = 12

    def initialize(@id : String, @columns : Int32, @rows : Int32, @tiles : Array(Tile),
                   @litter : Hash(String, Array(Item)) = {} of String => Array(Item),
                   @glow : Hash(String, Int32) = {} of String => Int32,
                   @ambient : Int32 = 0,
                   @fixtures : Hash(String, Fixture) = {} of String => Fixture,
                   @monsters : Hash(String, Monster) = {} of String => Monster,
                   @bands : Hash(String, Band) = {} of String => Band)
      wanted = @columns * @rows
      return if @tiles.size == wanted

      raise ArgumentError.new "floor #{@id} is #{@columns}x#{@rows} " \
                              "but holds #{@tiles.size} tiles, not #{wanted}"
    end

    # A floor of nothing but *terrain*. A generator carves one of these.
    def self.solid(id : String, columns : Int32, rows : Int32,
                   terrain : Terrain = Terrain::Granite) : Floor
      new id, columns, rows, Array.new(columns * rows) { Tile.new terrain }
    end

    # The floor in *path*. The floor takes its id from the file name.
    #
    # A floor file holds nothing but the map. The file name is the only place
    # an id can come from. Renaming a floor file makes a different floor.
    def self.load(path : Path | String) : Floor
      file = Path.new path

      parse File.basename(file.to_s, file.extension), File.read(file)
    end

    # The floor *text* names. One row per line.
    #
    # A row shorter than the longest row fills out with rock. An editor that
    # trims trailing whitespace then cannot change a floor.
    def self.parse(id : String, text : String) : Floor
      parse id, text.lines.map(&.chomp)
    end

    # :ditto:
    #
    # Three of the characters a floor file may hold are not terrain. Each sits
    # on an open square and says something extra about it.
    #
    # `Terrains::GLOW` is a square that glows on its own. `FixtureKind`'s
    # marks are a fitting standing on the square. Both are recorded apart from
    # the terrain, and `#to_map` writes the plain terrain back.
    #
    # Neither says what the square under it is made of, so `#under` takes that
    # from the squares beside it. A sconce in a dirt room stands on dirt.
    def self.parse(id : String, lines : Array(String)) : Floor
      rows = lines.reject(&.empty?)
      raise ArgumentError.new "floor #{id} has no rows" if rows.empty?

      columns = rows.max_of &.size
      read = ->(column : Int32, row : Int32) do
        line = rows[row]
        column < line.size ? line[column] : Terrains::FILL
      end

      tiles = Array(Tile).new columns * rows.size
      glow = {} of String => Int32
      fixtures = {} of String => Fixture
      monsters = {} of String => Monster
      bands = {} of String => Band

      rows.each_index do |row|
        columns.times do |column|
          mark = read.call column, row
          fitting = FixtureKind.from_mark? mark
          species = Species.from_mark? mark

          if fitting
            fixtures[spot column, row] = Fixture.new fitting[0], fitting[1],
              bolted_to(read, columns, rows.size, column, row)
            mark = under read, columns, rows.size, column, row
          elsif species
            # Each in a band of one. A generator will put several in one band
            # and this is where that will be decided.
            band = Band.new "#{id}-#{species.to_s.downcase}-#{column},#{row}",
              species.default.faction, sharing: species.default.sharing
            bands[band.id] = band
            monsters[spot column, row] = Monster.new species, column, row, band.id
            mark = under read, columns, rows.size, column, row
          elsif mark == Terrains::GLOW
            glow[spot column, row] = Terrains::GLOW_LIGHT
            mark = under read, columns, rows.size, column, row
          end

          tiles << Tile.new(Terrain.from_mark(mark))
        end
      end

      new id, columns, rows.size, tiles, glow: glow, fixtures: fixtures,
        monsters: monsters, bands: bands
    end

    # What the square at *column*, *row* is made of, for a mark that does not
    # say.
    #
    # The first square beside it that is ground to stand on, looked at west,
    # east, north and then south. A stone floor when none of them is.
    private def self.under(read, columns : Int32, rows : Int32,
                           column : Int32, row : Int32) : Char
      {% begin %}
        { {-1, 0}, {1, 0}, {0, -1}, {0, 1} }.each do |step|
          beside = {column + step[0], row + step[1]}
          next unless 0 <= beside[0] < columns && 0 <= beside[1] < rows

          mark = read.call beside[0], beside[1]
          found = Terrain.from_mark? mark
          return mark if found && found.floor?
        end
      {% end %}

      Terrain::StoneFloor.mark
    end

    # Which wall a fixture at *column*, *row* is bolted to.
    #
    # The one wall touching it on a cardinal side. `nil` when none touches it,
    # and `nil` when more than one does: a fixture in a corner or a corridor
    # has no one wall to be bolted to, so it stands on the floor.
    private def self.bolted_to(read, columns : Int32, rows : Int32,
                               column : Int32, row : Int32) : Direction?
      found = nil.as Direction?

      {Direction::West, Direction::East,
       Direction::North, Direction::South}.each do |direction|
        beside = direction.from column, row
        next unless 0 <= beside[0] < columns && 0 <= beside[1] < rows

        terrain = Terrain.from_mark? read.call(beside[0], beside[1])
        next unless terrain && terrain.blocks_move?

        return if found

        found = direction
      end

      found
    end

    # The width and the height.
    def size : {Int32, Int32}
      {@columns, @rows}
    end

    # Records that a tile, a glow or the ambient level changed. See
    # `#version`.
    protected def changed : Nil
      @version &+= 1
    end

    # Whether *x*, *y* is on the floor.
    def contains?(x : Int32, y : Int32) : Bool
      0 <= x < @columns && 0 <= y < @rows
    end

    # The square at *x*, *y*. The square has to be on the floor.
    def tile(x : Int32, y : Int32) : Tile
      @tiles[index x, y]
    end

    # :ditto: Answers `nil` for a square off the floor.
    def tile?(x : Int32, y : Int32) : Tile?
      return unless contains? x, y

      @tiles[index x, y]
    end

    # What the square at *x*, *y* is made of.
    def terrain(x : Int32, y : Int32) : Terrain
      tile(x, y).terrain
    end

    # Puts *tile* at *x*, *y*.
    def set(x : Int32, y : Int32, tile : Tile) : Nil
      changed
      @tiles[index x, y] = tile
    end

    # Makes the square at *x*, *y* out of *terrain*. Opening a door uses
    # this.
    def set(x : Int32, y : Int32, terrain : Terrain) : Nil
      set x, y, tile(x, y).with_terrain(terrain)
    end

    # Whether a creature could walk onto *x*, *y*. A square off the floor
    # answers false.
    def passable?(x : Int32, y : Int32) : Bool
      found = tile? x, y
      found ? found.passable? : false
    end

    # ------------------------------------------------------------ monsters

    # What is standing on *x*, *y*. `nil` for an empty square.
    def monster(x : Int32, y : Int32) : Monster?
      @monsters[Floor.spot x, y]?
    end

    # Whether anything is standing on *x*, *y*.
    def monster?(x : Int32, y : Int32) : Bool
      @monsters.has_key? Floor.spot(x, y)
    end

    # Puts *creature* on the square it says it is on. Answers whether it went.
    #
    # A square already holding something answers false and takes nothing. One
    # square holds one creature.
    def place(creature : Monster) : Bool
      return false unless contains? creature.x, creature.y
      return false if monster? creature.x, creature.y

      @monsters[Floor.spot creature.x, creature.y] = creature
      @bands[creature.band] ||= Band.new creature.band, creature.kind.faction,
        sharing: creature.kind.sharing
      true
    end

    # Takes whatever is standing on *x*, *y* off the floor. Answers it.
    def remove(x : Int32, y : Int32) : Monster?
      @monsters.delete Floor.spot(x, y)
    end

    # Moves what stands on *from* to *to*. Answers whether it moved.
    #
    # This is the one way a monster changes square. It keeps the floor's own
    # table and the monster's own position in step.
    def walk(from : {Int32, Int32}, to : {Int32, Int32}) : Bool
      creature = monster from[0], from[1]
      return false unless creature
      return false unless contains? to[0], to[1]
      return false if monster? to[0], to[1]

      @monsters.delete Floor.spot(from[0], from[1])
      creature.move_to to
      @monsters[Floor.spot to[0], to[1]] = creature
      true
    end

    # Yields every monster on this floor, with where it stands.
    def each_monster(& : Int32, Int32, Monster ->) : Nil
      @monsters.each_value { |creature| yield creature.x, creature.y, creature }
    end

    # The band *id* names. `nil` for a band this floor holds none of.
    def band(id : String) : Band?
      @bands[id]?
    end

    # Yields every band with a monster on this floor.
    def each_band(& : Band ->) : Nil
      @bands.each_value { |band| yield band }
    end

    # What the band *creature* belongs to knows about the character.
    #
    # A creature whose band this floor does not hold is asleep. There is no
    # band to have noticed anything.
    def awareness(creature : Monster) : Awareness
      band(creature.band).try(&.awareness) || Awareness::Asleep
    end

    # What the band *creature* belongs to is doing, for a readout.
    def doing(creature : Monster) : String
      found = band creature.band
      return Awareness::Asleep.label unless found

      you = found.knowledge?(@id).try(&.sighting Knowledge::PLAYER)
      found.awareness.label !you.nil?
    end

    # ------------------------------------------------------------ fixtures

    # What is fitted to *x*, *y*. `nil` for a square with nothing on it.
    def fixture(x : Int32, y : Int32) : Fixture?
      @fixtures[Floor.spot x, y]?
    end

    # Fits *fitting* to *x*, *y*. A `nil` takes whatever is there away.
    def set_fixture(x : Int32, y : Int32, fitting : Fixture?) : Nil
      key = Floor.spot x, y

      if fitting
        @fixtures[key] = fitting
      else
        @fixtures.delete key
      end
    end

    # Yields every fitted square, with what is on it.
    def each_fixture(& : Int32, Int32, Fixture ->) : Nil
      @fixtures.each do |spot, fitting|
        column, row = Floor.unspot spot
        yield column, row, fitting
      end
    end

    # How brightly *x*, *y* glows on its own. Zero for a square that does not.
    def glow_at(x : Int32, y : Int32) : Int32
      @glow[Floor.spot x, y]? || 0
    end

    # Makes *x*, *y* glow at *level*. A level of zero or less takes the glow
    # away.
    def set_glow(x : Int32, y : Int32, level : Int32) : Nil
      changed
      key = Floor.spot x, y

      if level > 0
        @glow[key] = level
      else
        @glow.delete key
      end
    end

    # Yields every square that glows on its own, with how brightly.
    def each_glow(& : Int32, Int32, Int32 ->) : Nil
      @glow.each do |spot, level|
        column, row = Floor.unspot spot
        yield column, row, level
      end
    end

    # ------------------------------------------------------------ spikes

    # The spike in the door at *x*, *y*. `nil` for a square with none.
    def spike(x : Int32, y : Int32) : DoorSpike?
      @spikes[Floor.spot x, y]?
    end

    # Whether the door at *x*, *y* has a spike in it.
    def spiked?(x : Int32, y : Int32) : Bool
      @spikes.has_key? Floor.spot(x, y)
    end

    # Drives *item* into the door at *x*, *y* from the side *side* points to.
    def drive_spike(x : Int32, y : Int32, side : Direction, item : Item) : Nil
      @spikes[Floor.spot x, y] = DoorSpike.new side, item
    end

    # Takes the spike out of the door at *x*, *y*. Answers it, or `nil` when
    # there was none.
    def pull_spike(x : Int32, y : Int32) : DoorSpike?
      @spikes.delete Floor.spot(x, y)
    end

    # Whether the spike in the door at *door* holds it shut against somebody
    # standing on *from*.
    #
    # The door holds against every square not on the spiked side. A square
    # beside the door along the wall counts as the far side.
    def spiked_against?(door : {Int32, Int32}, from : {Int32, Int32}) : Bool
      held = spike door[0], door[1]
      return false unless held

      across = (from[0] - door[0]) * held.side.dx + (from[1] - door[1]) * held.side.dy
      across <= 0
    end

    # The hit points left in the door at *x*, *y*.
    def door_health(x : Int32, y : Int32) : Int32
      @battered[Floor.spot x, y]? || WOODEN_DOOR
    end

    # Takes *damage* off the door at *x*, *y*. Answers what is left, never
    # less than zero.
    def batter(x : Int32, y : Int32, damage : Int32) : Int32
      left = Math.max door_health(x, y) - damage, 0
      @battered[Floor.spot x, y] = left
      left
    end

    # Forgets the damage to the door at *x*, *y*. A broken door has no hit
    # points left to keep.
    def mend_door(x : Int32, y : Int32) : Nil
      @battered.delete Floor.spot(x, y)
    end

    # Yields every spiked door, with its spike.
    def each_spike(& : Int32, Int32, DoorSpike ->) : Nil
      @spikes.each do |spot, held|
        column, row = Floor.unspot spot
        yield column, row, held
      end
    end

    # Whether a creature could see through *x*, *y*. A square off the floor
    # answers true.
    def blocks_sight?(x : Int32, y : Int32) : Bool
      found = tile? x, y
      found ? found.blocks_sight? : true
    end

    # Yields every square. In reading order.
    def each(& : Int32, Int32, Tile ->) : Nil
      @rows.times do |row|
        @columns.times { |column| yield column, row, @tiles[index column, row] }
      end
    end

    # Where the first square of *terrain* is. Answers `nil` when the floor
    # has none.
    #
    # `Game.entrance` uses this to find a staircase.
    def find(terrain : Terrain) : {Int32, Int32}?
      each do |column, row, tile|
        return {column, row} if tile.terrain == terrain
      end

      nil
    end

    # The terrain as text. One string per row. A floor file holds this form.
    # A save file holds it too.
    def to_map : Array(String)
      Array.new(@rows) do |row|
        String.build(@columns) do |line|
          @columns.times { |column| line << @tiles[index column, row].terrain.mark }
        end
      end
    end

    private def index(x : Int32, y : Int32) : Int32
      y * @columns + x
    end

    # ------------------------------------------------------------ the floor

    # The key the litter table uses for *x*, *y*.
    #
    # A string, because a JSON object key is a string and a save file holds
    # this table.
    def self.spot(x : Int32, y : Int32) : String
      "#{x},#{y}"
    end

    # The square a `#spot` key names.
    #
    # It reads the digits in place. `String#split` makes three strings per
    # key, which is most of what a walk over one of these tables costs.
    def self.unspot(spot : String) : {Int32, Int32}
      column = 0
      row = 0
      sign = 1
      across = true

      spot.each_byte do |byte|
        case byte
        when '-'.ord then sign = -1
        when ','.ord
          column *= sign
          sign = 1
          across = false
        else
          digit = byte.to_i - '0'.ord
          if across
            column = column * 10 + digit
          else
            row = row * 10 + digit
          end
        end
      end

      {column, row * sign}
    end

    # What is lying on *x*, *y*, oldest first. An empty array for a bare
    # square.
    def items(x : Int32, y : Int32) : Array(Item)
      @litter[Floor.spot(x, y)]? || [] of Item
    end

    # Whether anything is lying on *x*, *y*.
    def items?(x : Int32, y : Int32) : Bool
      found = @litter[Floor.spot(x, y)]?
      found ? !found.empty? : false
    end

    # Puts *item* on *x*, *y*.
    #
    # A stack joins one already there rather than making a second pile of the
    # same thing. The joined pile is marked as put down when either part was,
    # so automatic pickup leaves the whole of it. A putrid mass starts its
    # time on the floor afresh, and so does a pile one joins.
    def drop(x : Int32, y : Int32, item : Item) : Nil
      pile = @litter[Floor.spot(x, y)] ||= [] of Item
      found = pile.index &.stacks_with?(item)

      if found
        joined = pile[found].add item.count
        joined.set_down if item.dropped?
        joined.lay
        pile[found] = joined
      else
        item.lay
        pile << item
      end
    end

    # Takes *item* off *x*, *y*. Answers whether it was there.
    def take(x : Int32, y : Int32, item : Item) : Bool
      spot = Floor.spot x, y
      pile = @litter[spot]?
      return false unless pile

      found = pile.index &.same?(item)
      return false unless found

      pile.delete_at found
      @litter.delete spot if pile.empty?
      true
    end

    # Takes everything off *x*, *y* and answers it.
    def clear_items(x : Int32, y : Int32) : Array(Item)
      @litter.delete(Floor.spot(x, y)) || [] of Item
    end

    # Puts together the stacks on each square that stack and that the block
    # answers true for. The earlier stack keeps its place and its id.
    def restack(& : Item -> Bool) : Nil
      @litter.each_value do |pile|
        pile.replace Item.restacked(pile) { |item| yield item }
      end
    end

    # Every square with something on it, and what is on it.
    def each_pile(& : Int32, Int32, Array(Item) ->) : Nil
      @litter.each do |spot, pile|
        next if pile.empty?

        column, row = Floor.unspot spot
        yield column, row, pile
      end
    end

    # What a floor is in a save file.
    struct Stored
      include JSON::Serializable

      getter id : String
      getter map : Array(String)
      @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Array(Roguelike::Item))))]
      getter litter : Hash(String, Array(Item))
      @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Int32)))]
      getter glow : Hash(String, Int32)
      getter ambient : Int32
      @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::Fixture)))]
      getter fixtures : Hash(String, Fixture)
      @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::Monster)))]
      getter monsters : Hash(String, Monster)
      @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::Band)))]
      getter bands : Hash(String, Band)

      # Left out when no door is spiked, so a floor without one writes what
      # it wrote before spikes existed.
      @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::DoorSpike)))]
      getter spikes : Hash(String, DoorSpike)? = nil

      # Left out when no door is damaged, for the same reason.
      @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Int32)))]
      getter battered : Hash(String, Int32)? = nil

      def initialize(@id : String, @map : Array(String),
                     @litter : Hash(String, Array(Item)) = {} of String => Array(Item),
                     @glow : Hash(String, Int32) = {} of String => Int32,
                     @ambient : Int32 = 0,
                     @fixtures : Hash(String, Fixture) = {} of String => Fixture,
                     @monsters : Hash(String, Monster) = {} of String => Monster,
                     @bands : Hash(String, Band) = {} of String => Band,
                     @spikes : Hash(String, DoorSpike)? = nil,
                     @battered : Hash(String, Int32)? = nil)
      end
    end

    # The stored form of this floor.
    def stored : Stored
      Stored.new @id, to_map, @litter, @glow, @ambient, @fixtures, @monsters,
        @bands, @spikes.empty? ? nil : @spikes,
        @battered.empty? ? nil : @battered
    end

    def self.new(pull : JSON::PullParser) : Floor
      held = Stored.new pull
      floor = parse held.id, held.map
      held.litter.each { |spot, pile| floor.litter[spot] = pile }
      held.glow.each { |spot, level| floor.glow[spot] = level }
      held.fixtures.each { |spot, fitting| floor.fixtures[spot] = fitting }
      held.bands.each { |id, band| floor.bands[id] = band }
      held.monsters.each { |spot, creature| floor.monsters[spot] = creature }
      held.spikes.try &.each { |spot, spike| floor.spikes[spot] = spike }
      held.battered.try &.each { |spot, left| floor.battered[spot] = left }
      floor.ambient = held.ambient

      floor
    end

    def to_json(json : JSON::Builder) : Nil
      stored.to_json json
    end

    def ==(other : Floor) : Bool
      @id == other.id && @columns == other.columns &&
        @rows == other.rows && @tiles == other.tiles &&
        @litter == other.litter && @glow == other.glow &&
        @ambient == other.ambient && @fixtures == other.fixtures &&
        @monsters == other.monsters && @bands == other.bands &&
        @spikes == other.spikes && @battered == other.battered
    end

    def to_s(io : IO) : Nil
      io << "Floor(" << @id << ' ' << @columns << 'x' << @rows << ')'
    end
  end
end
