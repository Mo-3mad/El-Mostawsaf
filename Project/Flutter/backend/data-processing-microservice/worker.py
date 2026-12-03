"""
Background Worker - RabbitMQ Consumer

Standalone script that listens to the health_data_queue and processes
incoming health data asynchronously.

Features:
- Continuous message consumption
- AI processing simulation
- Error handling and retry logic
- Graceful shutdown
- Logging and monitoring

Usage:
    python worker.py
"""

import os
import json
import asyncio
import logging
import signal
import sys
from typing import Dict, Any
from datetime import datetime

import pika
from dotenv import load_dotenv

# Load environment variables
load_dotenv()

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)


class HealthDataWorker:
    """RabbitMQ Consumer Worker for health data processing"""

    def __init__(
        self,
        rabbitmq_url: str = "amqp://guest:guest@localhost:5672/",
        queue_name: str = "health_data_queue",
    ):
        """
        Initialize Worker

        Args:
            rabbitmq_url: RabbitMQ connection URL
            queue_name: Queue name to consume from
        """
        self.rabbitmq_url = rabbitmq_url
        self.queue_name = queue_name
        self._connection = None
        self._channel = None
        self._is_running = False

    def connect(self):
        """Establish connection to RabbitMQ"""
        try:
            logger.info(f"🔗 Connecting to RabbitMQ: {self.rabbitmq_url}")

            connection_params = pika.URLParameters(self.rabbitmq_url)
            connection_params.heartbeat = 600
            connection_params.blocked_connection_timeout = 300
            connection_params.connection_attempts = 5
            connection_params.retry_delay = 5

            self._connection = pika.BlockingConnection(connection_params)
            self._channel = self._connection.channel()

            # Declare queue (ensure it exists)
            self._channel.queue_declare(
                queue=self.queue_name,
                durable=True,
                arguments={
                    "x-message-ttl": 86400000,
                    "x-max-length": 100000,
                },
            )

            # Set prefetch count (process one message at a time)
            self._channel.basic_qos(prefetch_count=1)

            logger.info(
                f"✅ Connected to RabbitMQ, listening to: {self.queue_name}")

        except Exception as e:
            logger.error(f"❌ Failed to connect to RabbitMQ: {e}")
            raise

    def process_message(self, ch, method, properties, body):
        """
        Process incoming message from queue

        Args:
            ch: Channel
            method: Delivery method
            properties: Message properties
            body: Message body (JSON)
        """
        try:
            # Parse message
            data = json.loads(body)
            patient_id = data.get("patient_id", "unknown")
            reading_count = data.get("reading_count", 0)

            logger.info(
                f"📦 Received health data: patient={patient_id}, "
                f"readings={reading_count}"
            )

            # Process message (simulate AI processing)
            asyncio.run(self._process_health_data(data))

            # Acknowledge message (remove from queue)
            ch.basic_ack(delivery_tag=method.delivery_tag)

            logger.info(
                f"✅ Successfully processed health data for patient: {patient_id}")

        except json.JSONDecodeError as e:
            logger.error(f"❌ Invalid JSON message: {e}")
            # Reject message (don't requeue invalid messages)
            ch.basic_nack(delivery_tag=method.delivery_tag, requeue=False)

        except Exception as e:
            logger.error(f"❌ Error processing message: {e}")
            # Reject and requeue (retry later)
            ch.basic_nack(delivery_tag=method.delivery_tag, requeue=True)

    async def _process_health_data(self, data: Dict[str, Any]):
        """
        Process health data with AI (simulated)

        Args:
            data: Health data dictionary
        """
        try:
            patient_id = data.get("patient_id", "unknown")
            vitals = data.get("vitals", [])
            reading_count = len(vitals)

            logger.info(
                f"🤖 Starting AI processing for {reading_count} readings...")

            # Simulate AI processing time
            await asyncio.sleep(2)

            # Analyze vitals
            analysis = self._analyze_vitals(vitals)

            # Log results
            logger.info(f"✅ AI Processing Complete:")
            logger.info(f"   - Patient: {patient_id}")
            logger.info(f"   - Readings: {reading_count}")
            logger.info(f"   - Status: {analysis.get('status', 'unknown')}")
            logger.info(
                f"   - Heart Rate Avg: {analysis.get('heart_rate_avg', 'N/A')}")
            logger.info(f"   - SpO2 Avg: {analysis.get('spo2_avg', 'N/A')}")
            logger.info(f"   - Alerts: {analysis.get('alerts', 0)}")

            # TODO: Store results in MongoDB
            # await self._store_analysis(patient_id, analysis)

            # TODO: Send alerts if critical
            # if analysis.get('has_critical_alerts'):
            #     await self._send_alerts(patient_id, analysis)

        except Exception as e:
            logger.error(f"❌ AI processing failed: {e}")
            raise

    def _analyze_vitals(self, vitals: list) -> Dict[str, Any]:
        """
        Analyze vitals data (simulated AI analysis)

        Args:
            vitals: List of vital sign readings

        Returns:
            Analysis results dictionary
        """
        analysis = {
            "status": "normal",
            "heart_rate_avg": None,
            "spo2_avg": None,
            "temperature_avg": None,
            "alerts": 0,
            "has_critical_alerts": False,
            "processed_at": datetime.utcnow().isoformat(),
        }

        # Extract and analyze heart rate
        heart_rates = [
            v["value"] for v in vitals if v.get("type") == "heart_rate"
        ]
        if heart_rates:
            avg_hr = sum(heart_rates) / len(heart_rates)
            analysis["heart_rate_avg"] = round(avg_hr, 2)

            # Check for anomalies
            if any(hr > 120 or hr < 50 for hr in heart_rates):
                analysis["alerts"] += 1
                analysis["status"] = "warning"

        # Extract and analyze SpO2
        spo2_values = [
            v["value"] for v in vitals if v.get("type") == "spo2"
        ]
        if spo2_values:
            avg_spo2 = sum(spo2_values) / len(spo2_values)
            analysis["spo2_avg"] = round(avg_spo2, 2)

            # Check for critical SpO2
            if any(spo2 < 90 for spo2 in spo2_values):
                analysis["alerts"] += 1
                analysis["status"] = "critical"
                analysis["has_critical_alerts"] = True

        # Extract and analyze temperature
        temperatures = [
            v["value"] for v in vitals if v.get("type") == "temperature"
        ]
        if temperatures:
            avg_temp = sum(temperatures) / len(temperatures)
            analysis["temperature_avg"] = round(avg_temp, 2)

            # Check for fever
            if any(temp > 38.5 for temp in temperatures):
                analysis["alerts"] += 1
                if analysis["status"] == "normal":
                    analysis["status"] = "warning"

        return analysis

    def start(self):
        """Start consuming messages from queue"""
        try:
            self.connect()
            self._is_running = True

            logger.info(
                f"🎧 Starting to consume messages from: {self.queue_name}")
            logger.info("⏳ Press Ctrl+C to stop")

            # Set up message consumer
            self._channel.basic_consume(
                queue=self.queue_name,
                on_message_callback=self.process_message,
                auto_ack=False,  # Manual acknowledgment
            )

            # Start consuming
            self._channel.start_consuming()

        except KeyboardInterrupt:
            logger.info("\n🛑 Worker stopped by user")
            self.stop()
        except Exception as e:
            logger.error(f"❌ Worker error: {e}")
            self.stop()
            raise

    def stop(self):
        """Gracefully stop the worker"""
        logger.info("🛑 Stopping worker...")
        self._is_running = False

        try:
            if self._connection and self._connection.is_open:
                self._channel.stop_consuming()
                self._connection.close()
                logger.info("✅ RabbitMQ connection closed")
        except Exception as e:
            logger.error(f"❌ Error stopping worker: {e}")

    @property
    def is_running(self) -> bool:
        """Check if worker is running"""
        return self._is_running


def main():
    """Main entry point"""
    # Get configuration from environment
    rabbitmq_url = os.getenv(
        "RABBITMQ_URL", "amqp://guest:guest@localhost:5672/")
    queue_name = os.getenv("RABBITMQ_QUEUE_NAME", "health_data_queue")

    logger.info("=" * 60)
    logger.info("🚀 Health Data Processing Worker")
    logger.info("=" * 60)
    logger.info(f"RabbitMQ URL: {rabbitmq_url}")
    logger.info(f"Queue Name: {queue_name}")
    logger.info("=" * 60)

    # Create and start worker
    worker = HealthDataWorker(
        rabbitmq_url=rabbitmq_url,
        queue_name=queue_name,
    )

    # Handle graceful shutdown
    def signal_handler(sig, frame):
        logger.info("\n📴 Received shutdown signal")
        worker.stop()
        sys.exit(0)

    signal.signal(signal.SIGINT, signal_handler)
    signal.signal(signal.SIGTERM, signal_handler)

    # Start worker
    worker.start()


if __name__ == "__main__":
    main()
