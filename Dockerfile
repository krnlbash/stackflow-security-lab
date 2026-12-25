# StackFlow Security Lab - reproducible build-and-run environment.
#
#   docker build -t stackflow-security-lab .
#   docker run --rm -it stackflow-security-lab      # interactive, full colour
#
# The image compiles the lab and runs the unit-test suite at build time, so a
# successful build is itself a passing-tests guarantee.
FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends g++ clang make ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /lab
COPY . .

# Build the lab + tests, and run the tests (fails the build if any test fails).
RUN make all && make test

# Launch the interactive lab. Use `docker run -it` for colour and a prompt.
CMD ["./bin/stackflow_lab"]
