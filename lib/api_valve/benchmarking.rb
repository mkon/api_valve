module ApiValve
  module Benchmarking
    def benchmark
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      result = yield
      [result, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at]
    end
  end
end
