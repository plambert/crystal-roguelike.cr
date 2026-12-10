require "json"

# Lets `script/spec-parallel` run one spec binary as several processes.
#
# An example belongs to a part of its file. The part is named by the outer two
# groups around the example, such as `Roguelike::Generator every floor`.
#
# `ROGUELIKE_SPEC_SHARD` is `I/N`, and the process runs only shard I of N.
# `ROGUELIKE_SPEC_PLAN` names a file of `SHARD<TAB>KEY` lines, with paths from
# the project root. A key is `PATH<TAB>PART<TAB>EXAMPLE`, `PATH<TAB>PART` or
# `PATH`, and the shortest of them places everything under it that a longer
# key does not. An example in a file the plan does not name goes to a shard
# chosen from the file's path. So every example lands in exactly one shard.
#
# `ROGUELIKE_SPEC_REPORT` names a JSON file. The process writes its counts,
# its failed locations, and the seconds each part and each example took there
# when it ends.
module SpecParallel
  ROOT = Path[__DIR__].parent.parent

  # Example names are read once, before any example runs. An example without
  # a description is named after it runs, so a later read would differ.
  @@names = {} of UInt64 => String

  # The path from the project root of the file *example* is in.
  def self.file(example : Spectator::Example) : String
    return "" unless location = example.location?
    Path[location.file].relative_to(ROOT).to_posix.to_s
  end

  # The names of the outer two groups around *example*, below the root group.
  def self.part(example : Spectator::Example) : String
    names = [] of String
    example.group?.try &.ascend { |group| names << group.name?.to_s if group.group? }
    names.last(2).reverse!.join(' ').gsub(/\s+/, ' ')
  end

  # The description of *example*, or its line when it has none.
  def self.name(example : Spectator::Example) : String
    @@names[example.object_id] ||= begin
      name = example.name?
      name.is_a?(String) ? name.gsub(/\s+/, ' ') : "line #{example.location?.try(&.line)}"
    end
  end

  # The key of the part *example* is in.
  def self.key(example : Spectator::Example) : String
    "#{file(example)}\t#{part(example)}"
  end

  # The key of *example* itself.
  def self.example_key(example : Spectator::Example) : String
    "#{key(example)}\t#{name(example)}"
  end

  # Drops every example outside this process's shard.
  class Reject < Spectator::NodeFilter
    def initialize(@shard : Int32, @count : Int32, @plan : Hash(String, Int32))
    end

    def includes?(node) : Bool
      return false unless node.is_a?(Spectator::Example)
      file = SpecParallel.file(node)
      shard = @plan[SpecParallel.example_key(node)]? || @plan[SpecParallel.key(node)]? ||
              @plan.fetch(file) { file.bytes.sum(0) % @count }
      shard != @shard
    end
  end

  # Records the counts and the times, and writes them at the end.
  class Report < Spectator::Formatting::Formatter
    @parts = Hash(String, Float64).new(0.0)
    @examples = Hash(String, Float64).new(0.0)
    @mark = Time.instant

    def initialize(@path : String)
    end

    # The time since the last mark goes to the example starting or finishing,
    # which charges a group's setup to the part the group is in.
    private def charge(notification)
      now = Time.instant
      seconds = (now - @mark).total_seconds
      @parts[SpecParallel.key(notification.example)] += seconds
      @examples[SpecParallel.example_key(notification.example)] += seconds
      @mark = now
    end

    def start(notification)
      @mark = Time.instant
    end

    def example_started(notification)
      charge notification
    end

    def example_finished(notification)
      charge notification
    end

    def dump_summary(notification)
      report = notification.report
      counts = report.counts
      failed = report.failures.compact_map(&.location?).map(&.to_s)
      File.write @path, {
        examples:        counts.run,
        failures:        counts.fail,
        errors:          counts.error,
        pending:         counts.pending,
        remaining:       counts.remaining,
        failed:          failed,
        seconds:         @parts,
        example_seconds: @examples,
      }.to_json
    end
  end

  def self.configure(config) : Nil
    if path = ENV["ROGUELIKE_SPEC_REPORT"]?
      config.add_formatter Report.new(path)
    end

    return unless shard = ENV["ROGUELIKE_SPEC_SHARD"]?
    index, count = shard.split('/', 2).map(&.to_i)
    plan = {} of String => Int32
    if source = ENV["ROGUELIKE_SPEC_PLAN"]?
      File.each_line(source) do |line|
        number, key = line.split('\t', 2)
        plan[key] = number.to_i
      end
    end
    config.add_node_reject Reject.new(index, count, plan)
  end
end

Spectator.configure { |config| SpecParallel.configure config }
