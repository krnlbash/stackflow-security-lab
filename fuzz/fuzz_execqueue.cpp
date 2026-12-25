// Fuzz target: the hand-written ExecQueue (linked FIFO) must keep its size
// invariant and never leak, double-free, or use freed nodes under any random
// sequence of enqueue/dequeue operations. Run under AddressSanitizer: a leak or
// use-after-free in the node bookkeeping aborts the run.
#include <cstddef>
#include <cstdint>
#include <cstdlib>

#include "dsa/ExecQueue.hpp"

using stackflow::ExecQueue;

extern "C" int LLVMFuzzerTestOneInput(const std::uint8_t* data, std::size_t size) {
    ExecQueue<int> q;
    std::size_t expected = 0;

    for (std::size_t i = 0; i < size; ++i) {
        const std::uint8_t op = data[i];
        if (op & 1u) {
            q.enqueue(static_cast<int>(op));
            ++expected;
        } else {
            int out = 0;
            const bool got = q.dequeue(out);
            if (got) {
                if (expected == 0) std::abort();  // dequeued from a "empty" queue
                --expected;
            } else if (expected != 0) {
                std::abort();  // refused to dequeue a non-empty queue
            }
        }
        if (q.size() != expected) std::abort();  // size invariant broken
    }
    return 0;
}
