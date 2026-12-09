module Roguelike::Ui
  # Whether moves the person did not make one key at a time are held to the
  # frame rate.
  #
  # The frame rate is the least time between two such moves: the steps of a
  # run, an explore, a travel, a visit, a walk to a clicked square and an
  # errand's walk. `Play#frame_interval` says what it is. A step waits only
  # for what is left of it after the time the step took to work out and
  # draw, measured on the monotonic clock, so a fast build and a slow one
  # show the same pace, and a build slower than it waits for nothing.
  #
  # It is on for a person playing in a terminal. `--no-frame-rate` turns it
  # off, for a session nobody watches. The specs turn it off, and a spec
  # about the frame rate turns it on. A bot drives `Game` and never reaches
  # it.
  module FrameRate
    @@on = true

    # Whether such moves are held to the frame rate.
    def self.on? : Bool
      @@on
    end

    # Turns the frame rate on or off. Answers *on*.
    def self.on=(on : Bool) : Bool
      @@on = on
    end

    # How long the next move waits, for a move that began at *started* and
    # was drawn by *now*. What is left of *interval*, and never less than
    # nothing.
    def self.wait(interval : Time::Span, started : Time::Instant,
                  now : Time::Instant) : Time::Span
      {interval - (now - started), Time::Span.zero}.max
    end
  end
end
