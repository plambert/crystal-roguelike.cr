require "../spec_helper"

Spectator.describe Roguelike::Replay::HeaderFields do
  alias HeaderFields = Roguelike::Replay::HeaderFields

  def read(text : String) : HeaderFields?
    HeaderFields.read IO::Memory.new(text)
  end

  it "keeps the JSON text of each field and notes where the run lies" do
    text = %({"type":"header","seed":7,"run":"{\\"a\\":\\"}\\"}","every":25}\n{"type":"act"}\n)
    fields = read(text) || raise "the line did not read"

    expect(fields.fields).to eq({"type" => %("header"), "seed" => "7", "every" => "25"})
    expect(fields.header?).to be_true
    start, size = fields.run || raise "no run"
    expect(text.byte_slice(start, size)).to eq(%("{\\"a\\":\\"}\\"}"))
    expect(fields.size).to eq(text.index!('\n') + 1)
    expect(fields.newline?).to be_true
  end

  it "reads nested values, spaces and a line with no newline" do
    fields = read(%({ "n" : [1, {"b": "]}"}] , "x" : true , "y":null}))
      .try(&.fields) || raise "the line did not read"

    expect(fields).to eq({"n" => %([1, {"b": "]}"}]), "x" => "true", "y" => "null"})
  end

  it "is nil for a line that is not one JSON object" do
    expect(read %([1, 2]\n)).to be_nil
    expect(read %({"a":1} {"b":2}\n)).to be_nil
    expect(read %({"a":"cut\n"}\n)).to be_nil
    expect(read %({"a":1)).to be_nil
    expect(read "").to be_nil
  end

  it "is not a header when the type says otherwise" do
    expect(read(%({"type":"act","turn":1})).try(&.header?)).to be_false
    expect(read(%({"turn":1})).try(&.header?)).to be_false
  end

  it "puts a stand-in where the run was" do
    fields = read(%({"type":"header","run":"long","every":25})) || raise "the line did not read"

    expect(JSON.parse(fields.with_run %("short"))).to eq(
      JSON.parse(%({"type":"header","every":25,"run":"short"})))
  end
end
