FROM golang:1.26.8-bookworm@sha256:dc9ad6c05acc7a88e5b71bde60a5fe3bd4b9f0db209011711b464107438a8107 AS tools
FROM jenkins/jenkins:2.580.3-jdk25@sha256:4d85f6cf5a8939647921564952d12a5a761f32a3bc520c2f4e5c3cafa7ea660f
COPY --from=tools /usr/local/go /usr/local/go
COPY --from=tools /usr/bin/make /usr/local/bin/make
ENV PATH="/usr/local/go/bin:${PATH}" GOMAXPROCS=2
COPY --chown=jenkins:jenkins plugins/ /usr/share/jenkins/ref/plugins/
RUN go version && make --version && git --version
