// Fuzz target: the bounds-checked FixedArray must never corrupt memory, no
// matter what index a caller supplies. libFuzzer drives millions of random
// (index, value) operations; AddressSanitizer / UBSan flag any out-of-bounds
// access. A clean run is the proof that write_checked() is spatially safe.
#include <cstddef>
#include <cstdint>
#include <cstdlib>

#include "dsa/FixedArray.hpp"

using stackflow::FixedArray;

extern "C" int LLVMFuzzerTestOneInput(const std::uint8_t* data, std::size_t size) {
    FixedArray<std::uint8_t, 16> arr;

    for (std::size_t i = 0; i + 1 < size; i += 2) {
        std::size_t idx = data[i];
        const std::uint8_t val = data[i + 1];
        // Push roughly half the indices far out of range to stress the guard.
        if (idx & 1u) idx = (idx << 24) | 0xFFFFu;

        if (arr.write_checked(idx, val)) {
            // If the write was accepted, the index was in range and must read back.
            if (arr.at_checked(idx) != val) std::abort();
        }
    }
    return 0;
}
