module Roguelike
  module Replay
    # The top-level fields of the first line of a log, read a byte at a time.
    #
    # The header of a run carried on from a save holds the whole run in `run`,
    # and that field can be many megabytes long. This keeps the JSON text of
    # every other field and only notes where the text of `run` lies in the
    # file. Reading a header this way costs memory for its small fields alone.
    class HeaderFields
      # The JSON text of each field but `run`, by name. A name is kept as it
      # stands between its quotes.
      getter fields = {} of String => String

      # Where the JSON text of `run` lies, as its first byte and its size.
      # Bytes are counted from where the line starts. `nil` when the line has
      # no `run`.
      getter run : {Int64, Int64}? = nil

      # How many bytes the line takes, with its newline.
      getter size : Int64 = 0

      # Whether the line ends in a newline rather than at the end of the file.
      getter? newline : Bool = false

      # The fields of the line *io* is at the start of, or `nil` when that line
      # is not one JSON object. *io* is left somewhere inside the line or just
      # past it.
      def self.read(io : IO) : HeaderFields?
        new.tap &.scan(Scanner.new(io))
      rescue Malformed
        nil
      end

      # Whether the line calls itself a header.
      def header? : Bool
        @fields["type"]?.try { |text| String.from_json(text) == "header" } || false
      rescue JSON::ParseException
        false
      end

      # The JSON text of the field *name*.
      def [](name : String) : String
        @fields[name]? || raise Error.new "the header has no #{name}"
      end

      # The line again as one JSON object, with *stand_in* as the JSON text of
      # `run`.
      def with_run(stand_in : String) : String
        String.build do |io|
          io << '{'
          @fields.each_with_index do |(name, text), index|
            io << ',' unless index.zero?
            io << '"' << name << %(":) << text
          end
          if @run
            io << ',' unless @fields.empty?
            io << %("run":) << stand_in
          end
          io << '}'
        end
      end

      protected def scan(scanner : Scanner) : Nil
        byte = scanner.after_space
        raise Malformed.new unless byte == '{'.ord

        byte = scanner.after_space
        until byte == '}'.ord
          raise Malformed.new unless byte == '"'.ord

          name = scanner.key
          raise Malformed.new unless scanner.after_space == ':'.ord

          first = scanner.after_space || raise Malformed.new
          if name == "run"
            start = scanner.at - 1
            byte = scanner.value first, nil
            @run = {start, scanner.value_end - start}
          else
            text = IO::Memory.new
            byte = scanner.value first, text
            @fields[name] = text.to_s
          end

          byte = scanner.after_space if byte == ','.ord
        end

        case scanner.after_space
        when '\n'.ord then @newline = true
        when nil      then @newline = false
        else               raise Malformed.new
        end
        @size = scanner.at
      end

      # A line that is not one JSON object.
      class Malformed < Exception
      end

      # Reads JSON text a byte at a time and counts the bytes read.
      #
      # It knows only where strings, objects and arrays begin and end. The
      # line ends at a newline, so a newline anywhere else makes the line
      # malformed.
      class Scanner
        # How many bytes have been read.
        getter at : Int64 = 0

        # Where the last value read ends.
        getter value_end : Int64 = 0

        def initialize(@io : IO)
        end

        # The next byte that is not a space, or `nil` at the end of the file.
        def after_space : UInt8?
          loop do
            byte = next_byte
            return byte unless byte == ' '.ord || byte == '\t'.ord || byte == '\r'.ord
          end
        end

        # The text of a string whose opening quote has been read.
        def key : String
          text = IO::Memory.new
          string text
          text.to_s.rchop
        end

        # Reads the value that begins with *first*, writing its text to *keep*
        # when that is given. Answers the next byte after it that is not a
        # space.
        def value(first : UInt8, keep : IO?) : UInt8?
          keep.try &.write_byte first
          case first
          when '"'.ord
            string keep
          when '{'.ord, '['.ord
            nested keep
          else
            return bare keep
          end
          @value_end = @at
          after_space
        end

        # Reads to the end of a string whose opening quote has been read.
        private def string(keep : IO?) : Nil
          loop do
            byte = byte!
            keep.try &.write_byte byte
            case byte
            when '"'.ord then return
            when '\\'.ord
              escaped = byte!
              keep.try &.write_byte escaped
            end
          end
        end

        # Reads to the end of an object or an array whose opening bracket has
        # been read.
        private def nested(keep : IO?) : Nil
          depth = 1
          while depth > 0
            byte = byte!
            keep.try &.write_byte byte
            case byte
            when '"'.ord          then string keep
            when '{'.ord, '['.ord then depth += 1
            when '}'.ord, ']'.ord then depth -= 1
            end
          end
        end

        # Reads a number, `true`, `false` or `null`, up to the byte that ends
        # it. Answers that byte, or the next one that is not a space.
        private def bare(keep : IO?) : UInt8?
          loop do
            byte = next_byte
            case byte
            when nil, ','.ord, '}'.ord, '\n'.ord
              @value_end = byte ? @at - 1 : @at
              return byte
            when ' '.ord, '\t'.ord, '\r'.ord
              @value_end = @at - 1
              return after_space
            else
              keep.try &.write_byte byte
            end
          end
        end

        private def byte! : UInt8
          byte = next_byte
          raise Malformed.new if byte.nil? || byte == '\n'.ord
          byte
        end

        private def next_byte : UInt8?
          byte = @io.read_byte
          @at += 1 if byte
          byte
        end
      end
    end
  end
end
