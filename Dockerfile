FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends fortune-mod fortunes-min cowsay netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

# fortune and cowsay are installed under /usr/games
ENV PATH="/usr/games:${PATH}"

RUN useradd --system --create-home --uid 10001 wisecow
WORKDIR /app
COPY --chown=wisecow:wisecow wisecow.sh .
RUN chmod +x wisecow.sh && chown wisecow:wisecow /app

USER 10001
EXPOSE 4499
CMD ["./wisecow.sh"]
