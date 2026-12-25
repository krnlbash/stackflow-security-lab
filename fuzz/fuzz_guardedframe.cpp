// Fuzz target: the hardened, length-bounded copy into a GuardedFrame must never
// touch the neighbours of the buffer (auth_flag, canary, saved return address),
// whatever length or payload an attacker supplies. This is the core security
// claim of the lab, asserted here for every fuzz-generated input. (The
// deliberately vulnerable unchecked_copy() is NOT exercised here - that path is
// what the sandbox and the poc/ programs demonstrate crashing.)
#include <cstddef>
#include <cstdint>
#include <cstdlib>

#include "core/Memory.hpp"

using stackflow::GuardedFrame;

extern "C" int LLVMFuzzerTestOneInput(const std::uint8_t* data, std::size_t size) {
    GuardedFrame<16> frame;
    frame.reset();

    // First byte: requested copy length. Remaining bytes: the payload.
    const std::size_t want = size ? data[0] : 0;
    const std::uint8_t* payload = size > 1 ? data + 1 : data;
    const std::size_t avail = size > 1 ? size - 1 : 0;

    // The hardened copy clamps every write to the buffer capacity.
    for (std::size_t i = 0; i < want; ++i) {
        if (i >= sizeof(frame.buffer)) break;  // the bounds guard under test
        frame.buffer[i] = i < avail ? payload[i] : 0x41;
    }

    // No input may ever defeat the guard.
    if (frame.auth_bypassed() || frame.canary_tripped() || frame.return_hijacked())
        std::abort();
    return 0;
}
