FROM python:3.12-slim
WORKDIR /app
COPY roadpro_server.py /app/
RUN useradd --system --uid 10001 roadpro && mkdir /data && chown roadpro /data
USER roadpro
ENV ROADPRO_BIND=0.0.0.0 ROADPRO_DB=/data/roadpro_floor.sqlite3 PORT=8080
VOLUME ["/data"]
EXPOSE 8080
CMD ["python", "/app/roadpro_server.py"]
