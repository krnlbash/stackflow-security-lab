// A tiny libFuzzer-compatible driver so the fuzz targets build and run WITHOUT
// libFuzzer (i.e. with plain g++ on any platform). `make fuzz-smoke` links this
// with one target at a time: with no arguments it feeds a built-in smoke corpus
// plus a small exhaustive sweep; with file arguments it replays each as one
// input (handy for reproducing a libFuzzer crash file).
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

extern "C" int LLVMFuzzerTestOneInput(const std::uint8_t* data, std::size_t size);

int main(int argc, char** argv) {
    if (argc < 2) {
        const std::vector<std::vector<std::uint8_t>> seeds = {
            {}, {0}, {16}, {17}, {20}, {24}, {28}, {40},
            {0xFF, 0xFF, 0xFF, 0xFF}, {1, 2, 3, 4, 5, 6, 7, 8},
        };
        for (const auto& s : seeds) LLVMFuzzerTestOneInput(s.data(), s.size());

        // Exhaustive small sweep over lengths and byte patterns.
        std::uint8_t buf[128];
        for (int n = 0; n < 256; ++n) {
            for (int i = 0; i < 128; ++i) buf[i] = static_cast<std::uint8_t>(n + i);
            LLVMFuzzerTestOneInput(buf, static_cast<std::size_t>(n % 128));
        }
        std::printf("standalone fuzz smoke: OK\n");
        return 0;
    }

    for (int a = 1; a < argc; ++a) {
        std::FILE* f = std::fopen(argv[a], "rb");
        if (!f) { std::printf("skip (cannot open): %s\n", argv[a]); continue; }
        std::vector<std::uint8_t> buf;
        int c;
        while ((c = std::fgetc(f)) != EOF) buf.push_back(static_cast<std::uint8_t>(c));
        std::fclose(f);
        LLVMFuzzerTestOneInput(buf.data(), buf.size());
        std::printf("replayed %s (%zu bytes): OK\n", argv[a], buf.size());
    }
    return 0;
}
