# Runs the spec suite as several processes and reports one result.
#
#     script/spec-parallel [-j N] [--save-times] [COMPILER ARG...] [SPEC FILE...] [-- RUNTIME ARG...]
#
# The suite is compiled once. The binary then runs once per shard, each run
# selecting its examples through `spec/support/parallel.cr`. Shards are
# balanced by the seconds each part of a spec file took, read from
# `script/spec-times.tsv`. A part is the examples under one of the file's
# outer groups, so a slow file can be spread over several shards. The parts
# in `SPLIT` are placed one example at a time, and the parts in each list in
# `TOGETHER` are placed as one. A file missing from the table counts as the
# median file. The files in `SERIAL` run alone, in a last shard that starts
# when the others have finished.
#
# Each shard runs on one thread. `GC_MARKERS=1` stops the garbage collector
# from starting a marker thread per CPU in every shard. The runtime's monitor
# thread remains, and it sleeps most of the time.
#
# Each shard gets its own temporary directory and state directory. Its output
# goes to a log, and the combined failures, pending examples and counts are
# printed at the end. The exit status is 1 when any example failed or any
# shard did not finish.
#
# Arguments before `--` go to `crystal build`, except paths ending in `.cr`
# and directories, which select spec files the way `crystal spec` does.
# Arguments after `--` go to every shard.
#
# `-j N` sets the number of shards. It defaults to the number of CPUs.
# `--save-times` writes the seconds of every part that ran into the table.
# Run it with `-j 1` on a quiet machine, so the times are not inflated by
# shards competing for the CPU.
# `--no-build` runs the binary the last run compiled, as it is.
# `--keep` keeps each shard's output, plan and report, and says where.

require "file_utils"
require "json"

ROOT     = Path[__DIR__].parent
TIMES    = ROOT / "script" / "spec-times.tsv"
FAILURES = ROOT / ".spectator-failures"

# Spec files that cannot share the machine with other shards.
SERIAL = [] of String

# Parts that take longer than a shard should, placed one example at a time.
# A part belongs here only when its examples build nothing they share, since
# each shard that runs one of them builds that again.
SPLIT = [
  "spec/roguelike/ui/play_spec.cr\tRoguelike::Ui::Play the camera",
]

# Parts that read something built once for the file, kept in one shard so it
# is built once. The first of them to run is charged for it.
TOGETHER = [
  [
    "spec/roguelike/generator_spec.cr\tRoguelike::Generator every floor",
    "spec/roguelike/generator_spec.cr\tRoguelike::Generator layouts",
    "spec/roguelike/generator_spec.cr\tRoguelike::Generator the audit",
    "spec/roguelike/generator_spec.cr\tRoguelike::Generator the down staircase",
  ],
]

class Shard
  getter index : Int32

  # Plan keys: a file, or a file and a part, or a file, a part and an
  # example, joined by tabs.
  getter keys : Array(String)
  property log = ""
  property status : Process::Status? = nil
  property report : JSON::Any? = nil
  property elapsed = Time::Span.zero

  def initialize(@index, @keys)
  end

  def label(count) : String
    index == count ? "serial" : "#{index + 1}/#{count}"
  end
end

def usage(message) : NoReturn
  STDERR.puts "spec-parallel: #{message}"
  exit 2
end

jobs = System.cpu_count.to_i
save_times = false
build = true
keep = false
compiler_args = [] of String
runtime_args = [] of String
selected = [] of String

arguments = ARGV.dup
until arguments.empty?
  argument = arguments.shift
  case argument
  when "--"
    runtime_args.concat arguments
    arguments.clear
  when "-j", "--jobs"
    jobs = arguments.shift?.try(&.to_i?) || usage("#{argument} needs a number")
  when /\A(?:-j|--jobs=)(\d+)\z/
    jobs = $1.to_i
  when "--save-times"
    save_times = true
  when "--no-build"
    build = false
  when "--keep"
    keep = true
  when /\.cr\z/
    usage "no file #{argument}" unless File.file?(argument)
    selected << Path[argument].expand.relative_to(ROOT).to_posix.to_s
  else
    if Dir.exists?(argument)
      Dir["#{Path[argument].to_posix}/**/*_spec.cr"].each do |file|
        selected << Path[file].expand.relative_to(ROOT).to_posix.to_s
      end
    else
      compiler_args << argument
    end
  end
end
usage "-j must be at least 1" if jobs < 1

Dir.cd ROOT
files = (selected.empty? ? Dir["spec/**/*_spec.cr"] : selected).map { |file| Path[file].to_posix.to_s }.uniq!.sort!

# Seconds per part from the table, by file. A part in `SPLIT` has a line per
# example, whose part is the part and the example joined by a tab.
times = Hash(String, Hash(String, Float64)).new { |hash, file| hash[file] = {} of String => Float64 }
if File.exists?(TIMES)
  File.each_line(TIMES) do |line|
    next if line.blank? || line.starts_with?('#')
    fields = line.split('\t', 3)
    next unless fields.size == 3
    times[fields[1]][fields[2]] = fields[0].to_f
  end
end
known = times.values.map(&.values.sum).sort!
median = known.empty? ? 1.0 : known[known.size // 2]

# What to place, as a plan key and its seconds. A file with no times is
# placed whole.
singles = (files - SERIAL).flat_map do |file|
  parts = times[file]?
  if parts.nil? || parts.empty?
    [{file, median}]
  else
    parts.map { |part, seconds| {"#{file}\t#{part}", seconds} }
  end
end
work_items = singles.reject { |(key, _)| TOGETHER.any?(&.includes?(key)) }.map { |(key, seconds)| {[key], seconds} }
TOGETHER.each do |keys|
  present = singles.select { |(key, _)| keys.includes?(key) }
  work_items << {present.map(&.[0]), present.sum(&.[1])} unless present.empty?
end

# Longest first, each to the shard with the least so far. The suite cannot
# finish sooner than its slowest part.
loads = Array.new(jobs, 0.0)
members = Array.new(jobs) { [] of String }
placed = Set(String).new
work_items.sort_by! { |(keys, seconds)| {-seconds, keys.first} }.each do |(keys, seconds)|
  least = loads.index!(loads.min)
  loads[least] += seconds

  # A part or example the table does not know follows the longest one placed
  # under the same file or part.
  keys.each do |key|
    fields = key.split('\t')
    (1..fields.size).each do |size|
      prefix = fields[0, size].join('\t')
      members[least] << prefix if placed.add?(prefix)
    end
  end
end
shards = members.map_with_index { |list, index| Shard.new(index, list) }
serial = files & SERIAL
shards << Shard.new(jobs, serial) unless serial.empty?

work = Path[Dir.tempdir] / "roguelike-spec-parallel-#{Process.pid}"
Dir.mkdir_p work
at_exit { keep ? STDERR.puts("Shard output is in #{work}") : FileUtils.rm_rf(work.to_s) }

plan = work / "plan.tsv"
File.open(plan, "w") do |io|
  shards.each { |shard| shard.keys.each { |key| io << shard.index << '\t' << key << '\n' } }
end

# The binary sits at a fixed path so the compiler cache serves the next build.
Dir.mkdir_p "bin"
binary = Path["bin", "spec-parallel-suite"].expand.to_s
binary += ".exe" if {{ flag?(:win32) }}
entry = files.join('\n') { |file| %(require "./#{file}") }

compiled = Time.measure do
  if build
    STDERR.puts "Compiling #{files.size} spec files"
    built = Process.run ENV.fetch("CRYSTAL", "crystal"),
      ["build", "--stdin-filename", "spec-parallel-entry.cr", "-o", binary] + compiler_args,
      input: IO::Memory.new(entry), output: :inherit, error: :inherit
    exit 1 unless built.success?
  else
    usage "no #{binary} to run" unless File.exists?(binary)
  end
end
STDERR.puts "Compiled in #{compiled.total_seconds.round(1)}s, running #{shards.size} shards"

def run(shard : Shard, binary, plan, work, runtime_args, count) : Nil
  home = work / "shard-#{shard.index}"
  temp = home / "tmp"
  Dir.mkdir_p temp
  Dir.mkdir_p home / "state"
  shard.log = (home / "output.log").to_s
  report = home / "report.json"
  environment = {
    "ROGUELIKE_SPEC_SHARD"  => "#{shard.index}/#{count}",
    "ROGUELIKE_SPEC_PLAN"   => plan.to_s,
    "ROGUELIKE_SPEC_REPORT" => report.to_s,
    "GC_MARKERS"            => ENV.fetch("GC_MARKERS", "1"),
    "XDG_STATE_HOME"        => (home / "state").to_s,
    "TMPDIR"                => temp.to_s,
    "TMP"                   => temp.to_s,
    "TEMP"                  => temp.to_s,
  }
  began = Time.instant
  File.open(shard.log, "w") do |log|
    shard.status = Process.run binary, runtime_args, env: environment, output: log, error: log
  end
  shard.elapsed = Time.instant - began
  shard.report = JSON.parse(File.read(report)) if File.exists?(report)
end

# The parallel shards together, then the serial one.
def run_shards(shards, binary, plan, work, runtime_args, count) : Nil
  finished = Channel(Shard).new
  concurrent = shards.reject { |shard| shard.index == count }
  concurrent.each do |shard|
    spawn do
      run shard, binary, plan, work, runtime_args, count
      finished.send shard
    end
  end
  concurrent.size.times { done finished.receive, count }
  shards.select { |shard| shard.index == count }.each do |shard|
    run shard, binary, plan, work, runtime_args, count
    done shard, count
  end
end

def done(shard, count) : Nil
  report = shard.report
  said = report ? "#{report["examples"]} examples, #{report["failures"]} failures" : "no report"
  STDERR.puts "  shard #{shard.label(count)}: #{said} in #{shard.elapsed.total_seconds.round(1)}s"
end

running = Time.instant
run_shards shards, binary, plan, work, runtime_args, jobs
wall = Time.instant - running

def describe(status : Process::Status?) : String
  return "not run" unless status
  status.normal_exit? ? "exit #{status.exit_code}" : status.to_s
end

# A numbered block from one shard, renumbered to follow the blocks before it.
def blocks(text : String, heading : String, after : Int32) : {String, Int32}
  start = text.index("\n#{heading}\n")
  return {"", after} unless start
  rest = text[(start + heading.size + 2)..]
  stop = ["\nPending:\n", "\nFailures:\n", "\nFinished in "].compact_map { |marker| rest.index(marker) }.min? || rest.size
  section = rest[0, stop]
  highest = after
  renumbered = section.gsub(/^(\s*)(\d+)((?:\.\d+)?\) )/m) do
    number = $2.to_i + after
    highest = Math.max(highest, number)
    "#{$1}#{number}#{$3}"
  end
  {renumbered.strip('\n'), highest}
end

totals = Hash(String, Int64).new(0_i64)
failed_locations = [] of String
pending_text = [] of String
failure_text = [] of String
commands = [] of String
broken = [] of Shard
pending_count = 0
failure_count = 0

shards.each do |shard|
  text = File.exists?(shard.log) ? File.read(shard.log) : ""
  report = shard.report
  unless report && (status = shard.status) && (status.success? || report["failures"].as_i > 0)
    broken << shard
  end
  next unless report
  %w[examples failures errors pending remaining].each { |key| totals[key] += report[key].as_i64 }
  report["failed"].as_a.each { |location| failed_locations << location.as_s }

  section, pending_count = blocks(text, "Pending:", pending_count)
  pending_text << section unless section.empty?
  section, failure_count = blocks(text, "Failures:", failure_count)
  failure_text << section unless section.empty?
  if start = text.index("\nFailed examples:\n")
    text[start..].each_line { |line| commands << line if line.starts_with?("crystal spec ") }
  end
end

unless pending_text.empty?
  puts "\nPending:\n\n#{pending_text.join("\n\n")}"
end
unless failure_text.empty?
  puts "\nFailures:\n\n#{failure_text.join("\n\n")}"
end
broken.each do |shard|
  lines = File.exists?(shard.log) ? File.read_lines(shard.log) : [] of String
  puts "\nShard #{shard.label(jobs)} did not finish (#{describe shard.status}). " \
       "The end of its output:\n\n#{lines.last(40).join('\n')}"
end

slowest = shards.max_by?(&.elapsed)
puts
puts "Finished in #{wall.total_seconds.round(2)}s with #{shards.size} shards " \
     "(compile #{compiled.total_seconds.round(1)}s, slowest shard #{slowest.try(&.elapsed.total_seconds.round(1))}s)"
line = "#{totals["examples"]} examples, #{totals["failures"]} failures"
line += " (#{totals["errors"]} errors)" if totals["errors"] > 0
line += ", #{totals["pending"]} pending" if totals["pending"] > 0
line += ", #{totals["remaining"]} not run" if totals["remaining"] > 0
puts line
puts "#{broken.size} shards did not finish" unless broken.empty?
unless commands.empty?
  puts "\nFailed examples:\n\n#{commands.join('\n')}"
end

File.write FAILURES, failed_locations.join { |location| "#{location}\n" }

# A file that ran replaces the times of all its parts, so a part that is gone
# leaves. When runtime arguments may have chosen some examples only, the parts
# that ran replace their own times and the others stay. A file that ran
# nothing here, such as a spec for another platform, keeps its times, and a
# deleted file leaves.
if save_times
  measured = {} of String => Hash(String, Float64)
  shards.each do |shard|
    next unless report = shard.report
    report["seconds"].as_h.each do |key, seconds|
      next if SPLIT.includes?(key)
      file, _, part = key.partition('\t')
      (measured[file] ||= {} of String => Float64)[part] = seconds.as_f.round(3)
    end
    report["example_seconds"].as_h.each do |key, seconds|
      file, _, unit = key.partition('\t')
      next unless SPLIT.includes?(key.rpartition('\t')[0])
      units = measured[file] ||= {} of String => Float64
      units[unit] = (units.fetch(unit, 0.0) + seconds.as_f).round(3)
    end
  end
  times.select! { |file, _| File.exists?(file) }
  measured.each do |file, parts|
    runtime_args.empty? ? (times[file] = parts) : times[file].merge!(parts)
  end
  File.open(TIMES, "w") do |io|
    io.puts "# Seconds each part of a spec file takes, read by script/spec-parallel."
    io.puts "# Refresh with script/spec-parallel --save-times."
    times.keys.sort!.each do |file|
      times[file].keys.sort!.each { |part| io << times[file][part] << '\t' << file << '\t' << part << '\n' }
    end
  end
end

exit 1 unless broken.empty? && totals["failures"] == 0 && totals["remaining"] == 0
