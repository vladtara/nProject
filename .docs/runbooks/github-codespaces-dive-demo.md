# Dive demo in GitHub Codespaces

Copy and paste each block in order. No script files are needed. Stop if a command fails unexpectedly; the inefficient image's Dive check is the one expected failure.

## 1. Open a Codespace

In your GitHub repository, select **Code → Codespaces → Create codespace**. Open the terminal in the repository root.

```bash
docker version
docker info
```

Both commands must connect to the Docker server before you continue. [GitHub instructions](https://docs.github.com/en/codespaces/developing-in-a-codespace/creating-a-codespace-for-a-repository)

## 2. Install the tools

These commands assume an Ubuntu or Debian Codespace:

```bash
sudo apt-get update
sudo apt-get install -y asciinema curl
```

Download and install Dive:

```bash
curl -fL "https://github.com/wagoodman/dive/releases/download/v0.13.1/dive_0.13.1_linux_$(dpkg --print-architecture).deb" -o /tmp/dive-demo.deb
sudo apt-get install -y /tmp/dive-demo.deb
```

Check the versions:

```bash
dive --version
asciinema --version
```

Sources: [Dive release](https://github.com/wagoodman/dive/releases/tag/v0.13.1), [asciinema installation](https://docs.asciinema.org/manual/cli/installation/).

## 3. Start recording

Create a working directory and start a recorded Bash session:

```bash
mkdir -p demo/dive
cd demo/dive
asciinema rec -c bash dive-demo.cast
```

Wait for the new shell prompt. Everything you do in steps 4 through 7 will appear in the recording. If the recording file already exists, choose a new filename and use it in the playback and upload commands too.

## 4. Create your Dockerfiles

Paste this entire block to create the inefficient version:

```bash
cat > Dockerfile.bad <<'EOF'
FROM alpine:3.22
RUN dd if=/dev/urandom of=/tmp/build-cache bs=1M count=32
RUN rm /tmp/build-cache && printf 'Hello from the Dive demo\n' > /message.txt
CMD ["cat", "/message.txt"]
EOF
```

Paste this block to create the optimized version:

```bash
cat > Dockerfile.good <<'EOF'
FROM alpine:3.22
RUN dd if=/dev/urandom of=/tmp/build-cache bs=1M count=32 \
    && rm /tmp/build-cache \
    && printf 'Hello from the Dive demo\n' > /message.txt
CMD ["cat", "/message.txt"]
EOF
```

The bad version deletes a temporary file in a later layer, leaving its data in the earlier layer. The good version creates and deletes it in the same `RUN`, so the temporary file is not saved in the image layer. [Docker build guidance](https://docs.docker.com/build/building/best-practices/)

## 5. Build and run both images

```bash
docker build -f Dockerfile.bad -t dive-demo:bad .
docker build -f Dockerfile.good -t dive-demo:good .
```

Check that both images run:

```bash
docker run --rm dive-demo:bad
docker run --rm dive-demo:good
docker image ls dive-demo
```

Both containers should print `Hello from the Dive demo`. Compare their image sizes.

## 6. Test the inefficient image

```bash
dive --ci --lowestEfficiency=0.9 \
  --highestWastedBytes=disabled \
  --highestUserWastedPercent=disabled \
  dive-demo:bad
echo "Exit code: $?"
```

Expected: the `lowestEfficiency` rule fails and the exit code is nonzero. A Docker connection or image parsing error does not count as an efficiency failure.

`--ci` runs without the interactive interface. `--lowestEfficiency=0.9` requires at least 90% efficiency. The other two rules are disabled to test only the requested rule. [Dive CLI definitions](https://github.com/wagoodman/dive/blob/v0.13.1/cmd/root.go)

## 7. Test the optimized image

```bash
dive --ci --lowestEfficiency=0.9 \
  --highestWastedBytes=disabled \
  --highestUserWastedPercent=disabled \
  dive-demo:good
echo "Exit code: $?"
```

Expected: the efficiency check passes and the exit code is `0`. Leave the result visible briefly so viewers can read it.

In a real CI pipeline, run the Dive command after building the image and let its nonzero exit code fail the step. The `echo` commands here only display the exit codes for the demo.

## 8. Stop and review the recording

Exit the recorded shell:

```bash
exit
```

Back in the original terminal, play the recording:

```bash
asciinema play dive-demo.cast
```

Check that the recording shows the Dockerfiles, builds, failing check, passing check, and exit codes. [Recording and playback instructions](https://docs.asciinema.org/manual/cli/quick-start/)

## 9. Upload and share

Upload the reviewed recording:

```bash
asciinema upload dive-demo.cast
```

Open the returned URL and share it with the team. [Upload instructions](https://docs.asciinema.org/manual/cli/quick-start/#share-via-asciinemaorg)

Submit:

- The recording URL.
- `Dockerfile.bad` and `Dockerfile.good`.
- The actual efficiency values and exit codes from your run.
- This explanation: removing temporary files within the same build layer avoids storing their data in earlier layers.

Dive estimates wasted image space; its score does not measure application performance. [Dive documentation](https://github.com/wagoodman/dive)

## Verification status

Commands and options were checked against official documentation and Dive's source. The runbook has not been executed in a Codespace, and no recording has been created or uploaded.
