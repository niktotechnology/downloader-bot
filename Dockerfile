FROM python:3.11-slim

WORKDIR /app

# Install ffmpeg (required for audio and video merging)
RUN apt-get update && \
    apt-get install -y ffmpeg && \
    rm -rf /var/lib/apt/lists/*

# Copy requirements first for better caching
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy the rest of the application
COPY . .

# Expose the health check port
EXPOSE 10000

# Run the bot
CMD ["python", "app/bot.py"]