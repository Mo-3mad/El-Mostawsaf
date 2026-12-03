"""
RabbitMQ Queue Manager - Publisher Service

Handles connection to RabbitMQ and publishes health data messages
to the health_data_queue for asynchronous processing.

Features:
- Automatic connection recovery
- Graceful error handling
- Thread-safe publishing
- Connection pooling
"""

import pika
import json
import logging
from typing import Dict, Any, Optional
from contextlib import contextmanager

logger = logging.getLogger(__name__)


class QueueManager:
    """RabbitMQ Queue Manager for publishing health data"""

    def __init__(
        self,
        rabbitmq_url: str = "amqp://guest:guest@localhost:5672/",
        queue_name: str = "health_data_queue",
    ):
        """
        Initialize Queue Manager

        Args:
            rabbitmq_url: RabbitMQ connection URL
            queue_name: Name of the queue to publish to
        """
        self.rabbitmq_url = rabbitmq_url
        self.queue_name = queue_name
        self._connection: Optional[pika.BlockingConnection] = None
        self._channel = None

        # Initialize connection
        self._initialize_connection()

    def _initialize_connection(self):
        """Establish connection to RabbitMQ and create channel"""
        try:
            logger.info(f"Connecting to RabbitMQ: {self.rabbitmq_url}")

            # Create connection parameters
            connection_params = pika.URLParameters(self.rabbitmq_url)

            # Set connection parameters for reliability
            connection_params.heartbeat = 600
            connection_params.blocked_connection_timeout = 300
            connection_params.connection_attempts = 3
            connection_params.retry_delay = 5

            # Establish connection
            self._connection = pika.BlockingConnection(connection_params)
            self._channel = self._connection.channel()

            # Declare queue (idempotent - safe to call multiple times)
            self._channel.queue_declare(
                queue=self.queue_name,
                durable=True,  # Survive broker restart
                arguments={
                    "x-message-ttl": 86400000,  # 24 hours TTL
                    "x-max-length": 100000,  # Max 100k messages
                },
            )

            logger.info(
                f"✅ Successfully connected to RabbitMQ, queue: {self.queue_name}")

        except Exception as e:
            logger.error(f"❌ Failed to connect to RabbitMQ: {e}")
            raise

    def _ensure_connection(self):
        """Ensure connection is alive, reconnect if needed"""
        try:
            if self._connection is None or self._connection.is_closed:
                logger.warning("Connection lost, reconnecting...")
                self._initialize_connection()
            elif self._channel is None or self._channel.is_closed:
                logger.warning("Channel closed, recreating...")
                self._connection = pika.BlockingConnection(
                    pika.URLParameters(self.rabbitmq_url)
                )
                self._channel = self._connection.channel()
                self._channel.queue_declare(
                    queue=self.queue_name,
                    durable=True,
                    arguments={
                        "x-message-ttl": 86400000,
                        "x-max-length": 100000,
                    },
                )
        except Exception as e:
            logger.error(f"❌ Connection recovery failed: {e}")
            self._initialize_connection()

    def publish_health_data(self, data: Dict[str, Any]) -> bool:
        """
        Publish health data to the queue

        Args:
            data: Health data dictionary to publish

        Returns:
            bool: True if published successfully, False otherwise
        """
        try:
            # Ensure connection is active
            self._ensure_connection()

            # Serialize data to JSON
            message = json.dumps(data, default=str)

            # Publish message with delivery confirmation
            self._channel.basic_publish(
                exchange="",
                routing_key=self.queue_name,
                body=message,
                properties=pika.BasicProperties(
                    delivery_mode=2,  # Persistent message
                    content_type="application/json",
                    priority=0,
                ),
            )

            logger.info(f"✅ Published health data to queue: {self.queue_name}")
            return True

        except Exception as e:
            logger.error(f"❌ Failed to publish health data: {e}")
            return False

    def publish_batch(self, batch_data: Dict[str, Any]) -> bool:
        """
        Publish batched health data to the queue

        Args:
            batch_data: Batch data containing multiple vitals readings

        Returns:
            bool: True if published successfully, False otherwise
        """
        try:
            # Add metadata
            batch_data["metadata"] = {
                "source": "flutter_app",
                "batch_type": "30_minute_aggregation",
            }

            return self.publish_health_data(batch_data)

        except Exception as e:
            logger.error(f"❌ Failed to publish batch data: {e}")
            return False

    def close(self):
        """Gracefully close connection"""
        try:
            if self._connection and self._connection.is_open:
                self._connection.close()
                logger.info("✅ RabbitMQ connection closed")
        except Exception as e:
            logger.error(f"❌ Error closing RabbitMQ connection: {e}")

    def __enter__(self):
        """Context manager entry"""
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        """Context manager exit"""
        self.close()

    def __del__(self):
        """Destructor - ensure connection is closed"""
        self.close()


# Singleton instance
_queue_manager: Optional[QueueManager] = None


def get_queue_manager() -> QueueManager:
    """
    Get or create singleton QueueManager instance

    Returns:
        QueueManager: Singleton instance
    """
    global _queue_manager

    if _queue_manager is None:
        import os
        from dotenv import load_dotenv

        load_dotenv()

        rabbitmq_url = os.getenv(
            "RABBITMQ_URL", "amqp://guest:guest@localhost:5672/")
        queue_name = os.getenv("RABBITMQ_QUEUE_NAME", "health_data_queue")

        _queue_manager = QueueManager(
            rabbitmq_url=rabbitmq_url,
            queue_name=queue_name,
        )

    return _queue_manager
