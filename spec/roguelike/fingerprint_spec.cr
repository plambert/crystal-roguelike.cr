require "../spec_helper"
require "../support/scripted"

# The second process the cross-process specs read fingerprints from.
#
# A fingerprint has to be the same in two processes. No spec running in one
# process can show that. A fork will not do either. Crystal
# seeds `Object#hash` once at startup, and a child inherits the seed its
# parent was given, so anything built from it would agree for the wrong
# reason.
module SecondProcess
  @@built : Path? = nil

  # The project's own directory, which is where the compiler is run from so
  # that it finds `lib`.
  ROOT = Path[__DIR__].parent.parent

  # Where the built program is.
  #
  # It is built the first time it is wanted and kept for the rest of the
  # spec run. The compile takes a few seconds, and every spec here would
  # otherwise wait for it again.
  def self.binary : Path
    @@built ||= build
  end

  private def self.build : Path
    source = ROOT / "spec" / "support" / "fingerprints.cr"
    # Windows wants the extension, and the compiler writes a `.pdb` beside it.
    wanted = Path[File.tempname "roguelike-fingerprints", {{ flag?(:win32) ? ".exe" : nil }}]

    said = IO::Memory.new
    status = Process.run "crystal",
      ["build", "--no-debug", "-o", wanted.to_s, source.to_s],
      output: said, error: said, chdir: ROOT.to_s
    raise "building #{source} failed:\n#{said}" unless status.success?

    at_exit do
      File.delete? wanted
      {% if flag?(:win32) %}
        File.delete? wanted.parent / "#{wanted.stem}.pdb"
      {% end %}
    end
    wanted
  end

  # What the program printed when it was run with *arguments*.
  def self.fingerprints(*arguments : String) : Array(String)
    said = IO::Memory.new
    trouble = IO::Memory.new
    status = Process.run binary.to_s, arguments.to_a,
      output: said, error: trouble, chdir: ROOT.to_s
    raise "#{binary} #{arguments.join ' '} failed:\n#{trouble}" unless status.success?

    said.to_s.lines
  end
end

Spectator.describe Roguelike::Fingerprint do
  alias Game = Roguelike::Game
  alias Rng = Roguelike::Rng
  alias Scheme = Roguelike::Fingerprint::Scheme

  # A seed with a floor worth walking about on.
  SEED = 4271_u64

  # Strings that a JSON writer does not write out as they are.
  #
  # Every control byte is here, because a JSON writer spells each one out.
  # So are the two bytes that carry a backslash, the delete byte, and
  # characters of two, three and four bytes.
  AWKWARD = [
    "",
    "plain",
    %(a "quoted" word),
    "a\\backslash",
    "a/slash",
    "tab\tand\nnewline",
    "carriage\rreturn",
    "bell\aand\bbackspace",
    "form\ffeed",
    "vertical\vtab",
    "delete\u007fbyte",
    "caf\u00e9",
    "\u4e2d\u6587",
    "\u{1f600}",
  ] + (0x00..0x1f).map { |byte| "before#{byte.unsafe_chr}after" }

  describe "the canonical value" do
    it "says which scheme made it" do
      expect(Game.dug(Rng.new(SEED)).fingerprint(Scheme::Canonical))
        .to match /\Asha256:[0-9a-f]{64}\z/
    end

    it "is the digest of the canonical form" do
      game = Game.dug Rng.new(SEED)

      expect(game.fingerprint(Scheme::Canonical))
        .to eq described_class.digest(described_class.canonical(game))
    end

    # `#of` sends the canonical bytes to a digest and `#canonical` sends them
    # to a string. A run part way through has a floor the character has
    # looked at, which is the deepest part of a save and the part the two
    # would most easily differ over.
    it "is the digest of the canonical form of a run in progress" do
      game = Game.dug Rng.new(SEED)
      10.times { game.wait }
      game.look

      expect(game.player.memory).not_to be_empty
      expect(game.fingerprint(Scheme::Canonical))
        .to eq described_class.digest(described_class.canonical(game))
    end
  end

  # A set is a JSON array, and the canonical form keeps an array in the
  # order it was written. Earlier builds recorded canonical values over sets
  # in the order they were filled, so this build has to write them that way.
  describe "a set under the canonical scheme" do
    it "is written in the order it was filled" do
      game = Game.dug Rng.new(SEED)
      game.sighted << 900_002 << 900_001

      expect(game.to_json).to contain "900002,900001"
      expect(game.fingerprint(Scheme::Canonical))
        .to eq described_class.digest(described_class.canonical(described_class.counting { game.to_json }))
    end

    it "gives a different value when filled in another order" do
      kinds = [Roguelike::ItemKind::HealingPotion, Roguelike::ItemKind::HastePotion]

      one = Roguelike::Lore.new
      other = Roguelike::Lore.new
      kinds.each { |kind| one.known << kind }
      kinds.reverse.each { |kind| other.known << kind }

      expect(described_class.of one)
        .to eq described_class.digest(described_class.canonical(one.to_json))
      expect(described_class.of other)
        .to eq described_class.digest(described_class.canonical(other.to_json))
      expect(described_class.of one).not_to eq described_class.of(other)
    end
  end

  describe "the streamed value" do
    it "does not depend on the order a set of the run was filled" do
      one = Game.dug Rng.new(SEED)
      other = Game.dug Rng.new(SEED)
      one.sighted << 900_002 << 900_001
      other.sighted << 900_001 << 900_002

      expect(one.fingerprint).to eq other.fingerprint
      expect(one.fingerprint(Scheme::Canonical)).not_to eq other.fingerprint(Scheme::Canonical)
    end

    it "leaves a save in the order it was filled" do
      game = Game.dug Rng.new(SEED)
      game.sighted << 900_002 << 900_001

      game.fingerprint

      expect(game.to_json).to contain "900002,900001"
    end

    it "says which scheme made it" do
      expect(Game.dug(Rng.new(SEED)).fingerprint)
        .to match /\Asha256s:[0-9a-f]{64}\z/
    end

    it "is the digest of the run written without the fields it leaves out" do
      game = Game.dug Rng.new(SEED)
      10.times { game.wait }
      game.look
      written = described_class.streaming { game.to_json }

      expect(written).not_to contain %("log":)
      expect(game.fingerprint)
        .to eq described_class.digest(written, Scheme::Streamed)
    end

    it "differs from the canonical value of the same run" do
      game = Game.dug Rng.new(SEED)

      expect(game.fingerprint).not_to eq game.fingerprint(Scheme::Canonical)
    end

    it "answers the same string for two hashes filled in different orders" do
      kinds = [Roguelike::ItemKind::HealingPotion, Roguelike::ItemKind::HastePotion]
      looks = ["bubbling", "cloudy"]

      one = Roguelike::Lore.new
      other = Roguelike::Lore.new
      kinds.each_with_index { |kind, index| one.appearances[kind] = looks[index] }
      kinds.reverse.each_with_index { |kind, index| other.appearances[kind] = looks[1 - index] }

      expect(one.appearances.to_a).not_to eq other.appearances.to_a
      expect(described_class.streamed one).to eq described_class.streamed(other)
    end

    it "answers the same string for two sets filled in different orders" do
      kinds = [Roguelike::ItemKind::HealingPotion, Roguelike::ItemKind::HastePotion]

      one = Roguelike::Lore.new
      other = Roguelike::Lore.new
      kinds.each { |kind| one.known << kind }
      kinds.reverse.each { |kind| other.known << kind }

      expect(one.known.to_a).not_to eq other.known.to_a
      expect(described_class.streamed one).to eq described_class.streamed(other)
    end

    it "is the same after a run is saved and loaded" do
      bot = Roguelike::Trial::Bot.new SEED
      Scripted::TURNS.times { bot.turn unless bot.game.over? }
      game = bot.game
      loaded = Game.from_json game.to_json

      expect(game.floor.bands).not_to be_empty
      expect(loaded.fingerprint).to eq game.fingerprint
      expect(loaded.fingerprint(Scheme::Canonical)).to eq game.fingerprint(Scheme::Canonical)
    end
  end

  describe "a recorded value" do
    it "names the scheme that made it" do
      expect(Scheme.of "sha256:#{"0" * 64}").to eq Scheme::Canonical
      expect(Scheme.of "sha256s:#{"0" * 64}").to eq Scheme::Streamed
    end

    it "is matched by a run under the scheme it names" do
      game = Game.dug Rng.new(SEED)

      canonical = game.fingerprint Scheme::Canonical
      streamed = game.fingerprint

      expect(game.fingerprint(like: canonical)).to eq canonical
      expect(game.fingerprint(like: streamed)).to eq streamed
      expect(game.agrees? canonical).to be_true
      expect(game.agrees? streamed).to be_true
    end

    it "is not matched by a run in another state" do
      game = Game.dug Rng.new(SEED)
      canonical = game.fingerprint Scheme::Canonical
      streamed = game.fingerprint

      game.wait

      expect(game.agrees? canonical).to be_false
      expect(game.agrees? streamed).to be_false
    end
  end

  describe "the canonical form" do
    it "puts the fields of an object in order by name" do
      expect(described_class.canonical %({"b":1,"a":{"z":2,"y":3}}))
        .to eq %({"a":{"y":3,"z":2},"b":1})
    end

    it "leaves the order of an array alone" do
      expect(described_class.canonical %([3,1,2])).to eq "[3,1,2]"
    end

    it "keeps a number too large for Int64" do
      expect(described_class.canonical %({"seed":18446744073709551615}))
        .to eq %({"seed":18446744073709551615})
    end

    it "leaves the log of a run out" do
      expect(described_class.canonical %({"turn":1,"log":{"lines":["hello"]}}))
        .to eq %({"turn":1})
    end

    it "keeps a field called log deeper in the document" do
      expect(described_class.canonical %({"player":{"log":1}}))
        .to eq %({"player":{"log":1}})
    end

    # A field name and a string value are written out escaped. The standard
    # library builds a `JSON::Builder` for each one, and a late turn of a
    # long run has a hundred thousand of them, so this writes the bytes
    # itself. These cases say the bytes are the ones a builder writes.
    it "escapes a string the way a JSON writer does" do
      AWKWARD.each do |value|
        expect(described_class.canonical({"k" => value}.to_json))
          .to eq %({"k":#{value.to_json}})
      end
    end

    it "escapes a field name the way a JSON writer does" do
      AWKWARD.each do |value|
        expect(described_class.canonical({value => 1}.to_json))
          .to eq %({#{value.to_json}:1})
      end
    end

    it "answers the same string for two hashes filled in different orders" do
      kinds = [Roguelike::ItemKind::HealingPotion, Roguelike::ItemKind::HastePotion]
      looks = ["bubbling", "cloudy"]

      one = Roguelike::Lore.new
      other = Roguelike::Lore.new
      kinds.each_with_index { |kind, index| one.appearances[kind] = looks[index] }
      kinds.reverse.each_with_index { |kind, index| other.appearances[kind] = looks[1 - index] }

      expect(one.appearances.to_a).not_to eq other.appearances.to_a
      expect(described_class.of one).to eq described_class.of(other)
    end
  end

  describe "a run played twice in one process" do
    it "answers the same canonical fingerprint at every turn of a list of moves" do
      expect(Scripted.walked SEED, scheme: Scheme::Canonical)
        .to eq Scripted.walked(SEED, scheme: Scheme::Canonical)
    end

    it "answers the same canonical fingerprint at every turn of a bot's run" do
      expect(Scripted.played SEED, scheme: Scheme::Canonical)
        .to eq Scripted.played(SEED, scheme: Scheme::Canonical)
    end

    it "answers the same streamed fingerprint at every turn of a list of moves" do
      expect(Scripted.walked SEED).to eq Scripted.walked(SEED)
    end

    it "answers the same streamed fingerprint at every turn of a bot's run" do
      expect(Scripted.played SEED).to eq Scripted.played(SEED)
    end

    it "takes a fingerprint before the first move and after each one" do
      walked = Scripted.walked SEED

      expect(walked.size).to eq Scripted::MOVES.size + 1
      expect(walked.first).not_to eq walked.last
    end
  end

  describe "a run played in another process" do
    it "answers the same canonical fingerprint at every turn of a list of moves" do
      expect(SecondProcess.fingerprints "walk", SEED.to_s, Scripted::MOVES, "sha256")
        .to eq Scripted.walked(SEED, scheme: Scheme::Canonical)
    end

    it "answers the same canonical fingerprint at every turn of a bot's run" do
      expect(SecondProcess.fingerprints "play", SEED.to_s, Scripted::TURNS.to_s, "sha256")
        .to eq Scripted.played(SEED, scheme: Scheme::Canonical)
    end

    it "answers the same streamed fingerprint at every turn of a list of moves" do
      expect(SecondProcess.fingerprints "walk", SEED.to_s, Scripted::MOVES, "sha256s")
        .to eq Scripted.walked(SEED)
    end

    it "answers the same streamed fingerprint at every turn of a bot's run" do
      expect(SecondProcess.fingerprints "play", SEED.to_s, Scripted::TURNS.to_s, "sha256s")
        .to eq Scripted.played(SEED)
    end
  end

  describe "a state that differs" do
    it "answers a different canonical fingerprint for a different seed" do
      expect(Game.dug(Rng.new(SEED)).fingerprint(Scheme::Canonical))
        .not_to eq Game.dug(Rng.new(SEED + 1)).fingerprint(Scheme::Canonical)
    end

    it "answers a different canonical fingerprint after one more turn" do
      game = Game.dug Rng.new(SEED)
      before = game.fingerprint Scheme::Canonical

      game.wait

      expect(game.fingerprint(Scheme::Canonical)).not_to eq before
    end

    it "answers a different streamed fingerprint for a different seed" do
      expect(Game.dug(Rng.new(SEED)).fingerprint)
        .not_to eq Game.dug(Rng.new(SEED + 1)).fingerprint
    end

    it "answers a different streamed fingerprint after one more turn" do
      game = Game.dug Rng.new(SEED)
      before = game.fingerprint

      game.wait

      expect(game.fingerprint).not_to eq before
    end

    it "answers a different fingerprint when a number in the run changes" do
      game = Game.dug Rng.new(SEED)
      before = game.fingerprint

      game.player.hurt hp(1)

      expect(game.fingerprint).not_to eq before
    end
  end

  describe "the message log" do
    # A message is a rendering of what happened. What it reports is hashed
    # on its own. A line written outside `Game#perform` would otherwise part
    # a run from its own replay.
    it "leaves the fingerprint as it was" do
      game = Game.dug Rng.new(SEED)
      before = game.fingerprint
      canonical = game.fingerprint Scheme::Canonical

      game.log.add "You cannot go that way."

      expect(game.log.lines.last).to eq "You cannot go that way."
      expect(game.fingerprint).to eq before
      expect(game.fingerprint(Scheme::Canonical)).to eq canonical
    end

    it "is in the save after a fingerprint is taken" do
      game = Game.dug Rng.new(SEED)
      game.log.add "You cannot go that way."

      game.fingerprint

      expect(game.to_json).to contain %("log":)
    end

    it "is still in the save" do
      game = Game.dug Rng.new(SEED)
      game.log.add "You cannot go that way."

      expect(Game.from_json(game.to_json).log.lines.last)
        .to eq "You cannot go that way."
    end
  end

  describe "reading the map" do
    it "leaves the fingerprint as it was" do
      game = Game.dug Rng.new(SEED)
      before = game.fingerprint

      game.knowledge
      game.route_to({1, 1})
      game.way_to({1, 1})
      game.remembered_stairs Roguelike::Terrain::StairsDown

      expect(game.fingerprint).to eq before
    end

    it "puts no map in the save for a floor nobody has looked at" do
      game = Game.dug Rng.new(SEED)

      game.knowledge

      expect(game.player.memory).to be_empty
    end

    it "answers the map the character keeps once they have looked" do
      game = Game.dug Rng.new(SEED)

      game.look

      expect(game.knowledge).to be(game.player.knowledge)
    end
  end

  describe "drawing" do
    # A run drawn in a window, with its flames held still or wavering.
    def drawn(flicker : Bool) : Playing::Run
      run = Playing.open Game.start(Rng.new(Playing::SEED))
      run.play.flicker.burning = flicker
      run
    end

    it "does not change the fingerprint" do
      run = drawn true
      before = run.game.fingerprint

      run.render
      run.hover 10, 5
      run.resize 100, 30

      expect(run.game.fingerprint).to eq before
    end

    it "gives the same fingerprints with the flames wavering as without" do
      wavering = drawn true
      still = drawn false
      moves = %w[l . j . k .]

      found = moves.map do |move|
        wavering.press move
        wavering.play.waver
        wavering.render

        still.press move
        still.render

        {wavering.game.fingerprint, still.game.fingerprint}
      end

      found.each { |both| expect(both[0]).to eq both[1] }
      expect(found.first[0]).not_to eq found.last[0]
    end
  end
end
