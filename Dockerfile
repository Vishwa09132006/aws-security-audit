FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    awscli \
    python3 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /audit

COPY security_audit.sh .

ENTRYPOINT ["bash", "security_audit.sh"]
