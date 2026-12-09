module Roguelike::Ui
  # Whether a run in one direction is held to a pace on screen.
  #
  # With it on, the steps of a run are drawn no closer together than
  # `Play::RUN_STRIDE` of wall-clock time. A step waits only for what is
  # left of that after the time the step took to work out and draw, so a
  # fast build and a slow one show the same pace, and a build slower than
  # the pace waits for nothing.
  #
  # It is on for a person playing in a terminal. `--no-run-pace` turns it
  # off, for a session nobody watches. The specs turn it off, and a spec
  # about the pace turns it on. A bot drives `Game` and never reaches it.
  module RunPace
    @@on = true

    # Whether runs are held to the pace.
    def self.on? : Bool
      @@on
    end

    # Turns the pace on or off. Answers *on*.
    def self.on=(on : Bool) : Bool
      @@on = on
    end

    # How long the next step waits, for a step that began at *started* and
    # was drawn by *now*. What is left of *interval*, and never less than
    # nothing.
    def self.wait(interval : Time::Span, started : Time::Instant,
                  now : Time::Instant) : Time::Span
      {interval - (now - started), Time::Span.zero}.max
    end
  end
end
