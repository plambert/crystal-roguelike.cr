require "../spec_helper"

Spectator.describe Roguelike::Save::Lock do
  alias Save = Roguelike::Save

  # A lock file in a directory of its own, made for this example.
  def somewhere : Path
    Playing.store.root / "locks" / "Sparky.lock"
  end

  it "makes the file and its directory" do
    path = somewhere
    lock = Save::Lock.take path

    expect(lock.try &.held?).to be_true
    expect(File.exists? path).to be_true
  ensure
    lock.try &.release
  end

  # flock(2) and LockFileEx both tie the lock to one open file, so a second
  # open of the same file is refused in the same process as in another.
  it "refuses a second open of a file that is locked" do
    path = somewhere
    first = Save::Lock.take path

    expect(first).not_to be_nil
    expect(Save::Lock.take path).to be_nil
  ensure
    first.try &.release
  end

  it "takes the lock again once it is released" do
    path = somewhere
    first = Save::Lock.take path
    first.try &.release

    second = Save::Lock.take path

    expect(first.try &.held?).to be_false
    expect(second.try &.held?).to be_true
  ensure
    second.try &.release
  end

  it "says whether another open file holds the lock" do
    path = somewhere
    expect(Save::Lock.held? path).to be_false

    lock = Save::Lock.take path
    expect(Save::Lock.held? path).to be_true

    lock.try &.release
    expect(Save::Lock.held? path).to be_false
  end

  # Asking does not hold the lock, so a load straight after it works.
  it "leaves the lock free after asking" do
    path = somewhere
    Save::Lock.take(path).try &.release
    Save::Lock.held? path

    lock = Save::Lock.take path

    expect(lock).not_to be_nil
  ensure
    lock.try &.release
  end

  it "does nothing on a second release" do
    lock = Save::Lock.take somewhere
    lock.try &.release
    lock.try &.release

    expect(lock.try &.held?).to be_false
  end

  # A lock dropped by a process that went away is the same as one released:
  # the open file closes, and the operating system drops the lock with it.
  it "is free once the file holding it closes" do
    path = somewhere
    Dir.mkdir_p path.parent
    file = File.open path, "a+"
    file.flock_exclusive blocking: false
    expect(Save::Lock.take path).to be_nil

    file.close

    lock = Save::Lock.take path
    expect(lock).not_to be_nil
  ensure
    lock.try &.release
  end

  describe "on a store" do
    it "locks each name on its own" do
      store = Playing.store
      sparky = store.lock "Sparky"
      bolt = store.lock "Bolt"

      expect(sparky).not_to be_nil
      expect(bolt).not_to be_nil
      expect(store.lock "Sparky").to be_nil
    ensure
      sparky.try &.release
      bolt.try &.release
    end

    it "locks two names that make one file name as one" do
      store = Playing.store
      lock = store.lock "Sparky the Bold"

      expect(store.lock "Sparky the  Bold").to be_nil
      expect(store.open_elsewhere? "Sparky_the-Bold").to be_false
      expect(store.open_elsewhere? "Sparky-the-Bold").to be_true
    ensure
      lock.try &.release
    end

    it "keeps lock files out of the saves" do
      store = Playing.store
      lock = store.lock "Sparky"

      expect(store.lock_path("Sparky").parent).not_to eq store.directory
      expect(store.characters).to be_empty
    ensure
      lock.try &.release
    end

    it "says nothing is open for a name that makes no file name" do
      expect(Playing.store.open_elsewhere? "!!!").to be_false
    end
  end
end
