# Сборка из корня RC_ARENA:  docker build -f Multiplayer_Server/Dockerfile -t rc-server .
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1
RUN curl -sSfL -o /tmp/g.zip https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip \
 && unzip /tmp/g.zip -d /opt && mv /opt/Godot_v4.8-stable_linux.x86_64 /usr/local/bin/godot
COPY godot /app
RUN godot --headless --path /app --import
EXPOSE 8910
CMD ["godot", "--headless", "--path", "/app", "--", "--server"]
