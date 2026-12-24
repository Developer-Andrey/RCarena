FROM debian:bookworm-slim
WORKDIR /app
COPY . .
RUN chmod +x Multiplier_Server
CMD ["./Multiplier_Server.x86_64"]
