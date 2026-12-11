require "../../roguelike"

module Roguelike
  module Save
    # A claim on one character, held while one process plays it.
    #
    # The claim is an advisory lock on a file of its own, one for each name.
    # The operating system drops the lock when the file closes, and a process
    # that dies closes its files, so a crash or a kill leaves nothing to clear
    # up. `IO::FileDescriptor#flock_exclusive` takes it with flock(2) on Linux
    # and macOS and with `LockFileEx` on Windows. Both tie the lock to the one
    # open file, so a second open of the same file is refused even in the
    # same process.
    #
    # The lock is on a file beside the save rather than on the save itself.
    # Every write replaces the save by a rename, and the end of a run renames
    # it again, so a lock on the save would stay with a file nobody reads.
    #
    # The lock files stay on disk once made. Deleting one that another process
    # has just opened would let two processes lock two files of one name.
    class Lock
      # The file the lock is on.
      getter path : Path

      # The open file holding the lock, or `nil` once it is released or for a
      # lock the filesystem would not take.
      @file : File?

      # Takes the lock at *path*. Answers `nil` when another open file holds
      # it.
      #
      # A filesystem that cannot lock at all, or a directory that cannot be
      # written, answers a lock that holds nothing. Locking keeps two windows
      # off one save, and it is not worth refusing every load to do it where
      # it cannot work.
      def self.take(path : Path) : Lock?
        file = opened path
        return new path, nil unless file

        begin
          file.flock_exclusive blocking: false
        rescue error : IO::Error
          file.close
          return if busy? error

          return new path, nil
        end

        new path, file
      end

      # Whether another open file holds the lock at *path*.
      #
      # It asks for a shared lock and gives it straight back. A file that is
      # not there is held by nobody.
      def self.held?(path : Path) : Bool
        return false unless File.exists? path

        File.open path, "r" do |file|
          file.flock_shared blocking: false
          file.flock_unlock
          false
        rescue error : IO::Error
          busy? error
        end
      rescue File::Error
        false
      end

      # The file at *path*, opened to hold a lock, or `nil` when it cannot be.
      private def self.opened(path : Path) : File?
        Dir.mkdir_p path.parent
        File.open path, "a+"
      rescue File::Error
        nil
      end

      # Whether *error* says that another open file holds the lock.
      private def self.busy?(error : IO::Error) : Bool
        {% if flag?(:win32) %}
          error.os_error == WinError::ERROR_LOCK_VIOLATION
        {% else %}
          error.os_error.in? Errno::EWOULDBLOCK, Errno::EAGAIN
        {% end %}
      end

      protected def initialize(@path : Path, @file : File?)
      end

      # Whether this holds the lock.
      def held? : Bool
        !@file.nil?
      end

      # Gives the lock up. Doing it twice does nothing.
      #
      # The lock is dropped before the file closes, because Windows may take a
      # while to drop the locks of a file that closed with them held.
      def release : Nil
        file = @file
        return unless file

        @file = nil
        begin
          file.flock_unlock
        rescue IO::Error
        end
        file.close
      end
    end
  end
end
