CXX ?= g++
CXXFLAGS = -std=c++17 -O2 -Wall -Wextra -Wpedantic -Iinclude
BIN_DIR = bin

# Hand-written data structures (FixedArray is header-only).
DSA_SRCS = src/dsa/CallStack.cpp \
           src/dsa/SnapshotList.cpp \
           src/dsa/ExecQueue.cpp \
           src/dsa/AttackTree.cpp

# One translation unit per weakness class, plus the catalogue registry.
ATTACK_SRCS = src/attacks/StackOverflow.cpp \
              src/attacks/OffByOne.cpp \
              src/attacks/UseAfterFree.cpp \
              src/attacks/DoubleFree.cpp \
              src/attacks/IntegerOverflow.cpp \
              src/attacks/FormatString.cpp \
              src/attacks/ReturnAddress.cpp \
              src/attacks/Registry.cpp

# Interactive teaching modes (guided lessons + spot-the-bug quiz).
LEARN_SRCS = src/learn/LearnMode.cpp \
             src/learn/Challenge.cpp \
             src/learn/Sandbox.cpp

LAB_SRCS  = src/main.cpp $(DSA_SRCS) $(ATTACK_SRCS) $(LEARN_SRCS)
TEST_SRCS = tests/test_dsa.cpp tests/test_attacks.cpp tests/test_learn.cpp \
            $(DSA_SRCS) $(ATTACK_SRCS) $(LEARN_SRCS)

# Genuine undefined-behaviour proofs, compiled under sanitizers (Linux/clang/gcc).
POC_SRCS = $(wildcard poc/*.c)
POC_BINS = $(patsubst poc/%.c,$(BIN_DIR)/poc_%,$(POC_SRCS))

# Fuzzing: real libFuzzer runs need clang; the smoke driver runs anywhere.
FUZZ_CXX   ?= clang++
FUZZ_TIME  ?= 20
FUZZFLAGS   = -std=c++17 -g -O1 -Iinclude -fsanitize=fuzzer,address,undefined -fno-omit-frame-pointer
SMOKEFLAGS  = -std=c++17 -O1 -Wall -Wextra -Iinclude

.PHONY: all test run asan clean fuzz fuzz-smoke coverage tidy cppcheck

all: $(BIN_DIR)/stackflow_lab $(BIN_DIR)/test_suite

$(BIN_DIR):
	@mkdir -p $(BIN_DIR)

$(BIN_DIR)/stackflow_lab: $(LAB_SRCS) | $(BIN_DIR)
	$(CXX) $(CXXFLAGS) $(LAB_SRCS) -o $@

$(BIN_DIR)/test_suite: $(TEST_SRCS) | $(BIN_DIR)
	$(CXX) $(CXXFLAGS) $(TEST_SRCS) -o $@

# Build and run the unit tests.
test: $(BIN_DIR)/test_suite
	./$(BIN_DIR)/test_suite

# Build and launch the interactive lab.
run: $(BIN_DIR)/stackflow_lab
	./$(BIN_DIR)/stackflow_lab

# Compile each proof-of-concept under AddressSanitizer + UBSan. Each PoC is
# expected to ABORT at runtime (the sanitizer firing is the proof), so the CI
# job runs them with that expectation.
$(BIN_DIR)/poc_%: poc/%.c | $(BIN_DIR)
	$(CC) -std=c11 -g -O1 -fno-builtin -fsanitize=address,undefined -fno-omit-frame-pointer $< -o $@

asan: $(POC_BINS)
	@echo "Built sanitizer PoCs: $(POC_BINS)"

# Portable fuzz smoke test: drive every harness over a built-in corpus with the
# default compiler (no libFuzzer needed). Runs on Windows, Linux and in CI.
fuzz-smoke: | $(BIN_DIR)
	$(CXX) $(SMOKEFLAGS) fuzz/fuzz_fixedarray.cpp fuzz/standalone_main.cpp -o $(BIN_DIR)/fuzz_fixedarray
	$(CXX) $(SMOKEFLAGS) fuzz/fuzz_execqueue.cpp src/dsa/ExecQueue.cpp fuzz/standalone_main.cpp -o $(BIN_DIR)/fuzz_execqueue
	$(CXX) $(SMOKEFLAGS) fuzz/fuzz_guardedframe.cpp fuzz/standalone_main.cpp -o $(BIN_DIR)/fuzz_guardedframe
	./$(BIN_DIR)/fuzz_fixedarray
	./$(BIN_DIR)/fuzz_execqueue
	./$(BIN_DIR)/fuzz_guardedframe

# Coverage-guided fuzzing (needs clang). Each target runs FUZZ_TIME seconds and
# must survive; a crash means a real memory-safety bug was found. Override with
# `make fuzz FUZZ_TIME=120`.
fuzz: | $(BIN_DIR)
	$(FUZZ_CXX) $(FUZZFLAGS) fuzz/fuzz_fixedarray.cpp -o $(BIN_DIR)/fuzz_fixedarray
	$(FUZZ_CXX) $(FUZZFLAGS) fuzz/fuzz_execqueue.cpp src/dsa/ExecQueue.cpp -o $(BIN_DIR)/fuzz_execqueue
	$(FUZZ_CXX) $(FUZZFLAGS) fuzz/fuzz_guardedframe.cpp -o $(BIN_DIR)/fuzz_guardedframe
	./$(BIN_DIR)/fuzz_fixedarray   -max_total_time=$(FUZZ_TIME) -print_final_stats=1
	./$(BIN_DIR)/fuzz_execqueue    -max_total_time=$(FUZZ_TIME) -print_final_stats=1
	./$(BIN_DIR)/fuzz_guardedframe -max_total_time=$(FUZZ_TIME) -print_final_stats=1

# Line coverage of the unit-test suite (needs gcov + gcovr).
coverage: | $(BIN_DIR)
	$(CXX) -std=c++17 -O0 -g --coverage -Iinclude $(TEST_SRCS) -o $(BIN_DIR)/test_suite_cov
	./$(BIN_DIR)/test_suite_cov
	gcovr --root . --filter 'include/' --filter 'src/' --exclude 'tests/' \
	      --print-summary --html-details $(BIN_DIR)/coverage.html
	@echo "HTML coverage report: $(BIN_DIR)/coverage.html"

# Static analysis. cppcheck is the gating check; clang-tidy is advisory.
cppcheck:
	cppcheck --std=c++17 --enable=warning,performance,portability --inline-suppr \
	         --error-exitcode=1 --suppress=missingIncludeSystem -Iinclude src fuzz

tidy:
	clang-tidy $(LAB_SRCS) -- $(CXXFLAGS)

clean:
	rm -rf $(BIN_DIR) *.o *.out *.gcno *.gcda *.gcov
