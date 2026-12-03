"""
Data Processing Microservice - FastAPI Application

Enterprise-grade API Gateway for health data ingestion.
Receives batched vitals data from Flutter app and queues
it for asynchronous AI processing via RabbitMQ.

Architecture:
- FastAPI for high-performance async HTTP
- RabbitMQ for message queuing
- Asynchronous processing (non-blocking)
- Returns 202 Accepted immediately
"""

import os
import logging
from typing import Dict, Any, List
from datetime import datetime

from fastapi import FastAPI, HTTPException, BackgroundTasks
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from dotenv import load_dotenv

from services.queue_manager import get_queue_manager, QueueManager

# Load environment variables
load_dotenv()

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Initialize FastAPI app
app = FastAPI(
    title="Health Data Processing Microservice",
    description="Enterprise microservice for processing BLE health data with AI",
    version="1.0.0",
    docs_url="/api/docs",
    redoc_url="/api/redoc",
)

# CORS Middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:8080",  # Flutter web
        "http://localhost:3000",  # Flutter web dev
        "capacitor://localhost",  # Mobile
        "ionic://localhost",  # Mobile
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ==================== Request/Response Models ====================


class VitalSign(BaseModel):
    """Single vital sign reading"""

    patient_id: str = Field(..., description="Patient unique identifier")
    device_id: str = Field(..., description="BLE device identifier")
    type: str = Field(..., description="Vital type (e.g., heart_rate, spo2)")
    value: float = Field(..., description="Vital value")
    secondary_value: float | None = Field(
        None, description="Secondary value (e.g., diastolic BP)")
    timestamp: str = Field(..., description="ISO-8601 timestamp")
    quality: float = Field(..., ge=0.0, le=1.0,
                           description="Data quality (0.0-1.0)")


class VitalsBatchRequest(BaseModel):
    """Batch vitals data from Flutter app (30-minute aggregation)"""

    patient_id: str = Field(..., description="Patient unique identifier")
    vitals: List[VitalSign] = Field(..., min_items=1,
                                    max_items=1000, description="List of vital signs")
    batch_start: str = Field(..., description="Batch start timestamp")
    batch_end: str = Field(..., description="Batch end timestamp")
    reading_count: int = Field(..., description="Number of readings in batch")
    metadata: Dict[str, Any] = Field(
        default_factory=dict, description="Additional metadata")


class ApiResponse(BaseModel):
    """Standard API response"""

    success: bool
    message: str
    data: Dict[str, Any] | None = None
    timestamp: str


# ==================== Health Check Endpoints ====================


@app.get("/api/health", response_model=ApiResponse)
async def health_check():
    """Health check endpoint"""
    return ApiResponse(
        success=True,
        message="Service is running",
        data={"service": "data-processing-microservice", "version": "1.0.0"},
        timestamp=datetime.utcnow().isoformat(),
    )


@app.get("/api/ready")
async def readiness_check():
    """Readiness check - verifies RabbitMQ connection"""
    try:
        queue_manager = get_queue_manager()
        queue_manager._ensure_connection()

        return {
            "status": "ready",
            "rabbitmq": "connected",
            "timestamp": datetime.utcnow().isoformat(),
        }
    except Exception as e:
        logger.error(f"Readiness check failed: {e}")
        raise HTTPException(status_code=503, detail="Service not ready")


# ==================== Main Endpoints ====================


@app.post("/api/v1/vitals/batch", response_model=ApiResponse, status_code=202)
async def submit_vitals_batch(request: VitalsBatchRequest):
    """
    Submit batched vitals data for AI processing

    This endpoint receives 30-minute batched health data from the Flutter app.
    Instead of processing immediately, it queues the data for asynchronous
    processing and returns 202 Accepted.

    Args:
        request: VitalsBatchRequest containing batched vitals data

    Returns:
        ApiResponse with 202 Accepted status
    """
    try:
        logger.info(
            f"Received vitals batch: patient={request.patient_id}, "
            f"readings={request.reading_count}"
        )

        # Prepare payload for queue
        payload = {
            "patient_id": request.patient_id,
            "vitals": [v.model_dump() for v in request.vitals],
            "batch_start": request.batch_start,
            "batch_end": request.batch_end,
            "reading_count": request.reading_count,
            "metadata": request.metadata,
            "received_at": datetime.utcnow().isoformat(),
        }

        # Publish to RabbitMQ queue
        queue_manager = get_queue_manager()
        success = queue_manager.publish_batch(payload)

        if not success:
            logger.error("Failed to queue vitals batch")
            raise HTTPException(
                status_code=503,
                detail="Failed to queue data for processing",
            )

        logger.info(
            f"✅ Vitals batch queued successfully: {request.reading_count} readings")

        return ApiResponse(
            success=True,
            message="Vitals batch accepted for processing",
            data={
                "batch_id": f"batch_{datetime.utcnow().timestamp()}",
                "reading_count": request.reading_count,
                "status": "queued",
                "estimated_processing_time": "2-5 minutes",
            },
            timestamp=datetime.utcnow().isoformat(),
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"❌ Error submitting vitals batch: {e}")
        raise HTTPException(
            status_code=500,
            detail=f"Internal server error: {str(e)}",
        )


@app.post("/api/v1/vitals/single", response_model=ApiResponse, status_code=202)
async def submit_single_vital(vital: VitalSign):
    """
    Submit a single vital sign reading

    For real-time critical alerts that shouldn't wait for batch processing.

    Args:
        vital: Single vital sign reading

    Returns:
        ApiResponse with 202 Accepted status
    """
    try:
        logger.info(
            f"Received single vital: patient={vital.patient_id}, type={vital.type}")

        payload = {
            "patient_id": vital.patient_id,
            "vitals": [vital.model_dump()],
            "batch_start": vital.timestamp,
            "batch_end": vital.timestamp,
            "reading_count": 1,
            "metadata": {"urgent": True},
            "received_at": datetime.utcnow().isoformat(),
        }

        queue_manager = get_queue_manager()
        success = queue_manager.publish_health_data(payload)

        if not success:
            raise HTTPException(
                status_code=503,
                detail="Failed to queue vital sign",
            )

        return ApiResponse(
            success=True,
            message="Vital sign accepted for processing",
            data={
                "vital_id": f"vital_{datetime.utcnow().timestamp()}",
                "type": vital.type,
                "status": "queued",
            },
            timestamp=datetime.utcnow().isoformat(),
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"❌ Error submitting vital sign: {e}")
        raise HTTPException(status_code=500, detail=str(e))


# ==================== Startup/Shutdown Events ====================


@app.on_event("startup")
async def startup_event():
    """Initialize services on startup"""
    logger.info("🚀 Starting Data Processing Microservice...")

    try:
        queue_manager = get_queue_manager()
        logger.info("✅ RabbitMQ connection established")
    except Exception as e:
        logger.warning(
            f"⚠️ RabbitMQ connection failed (will retry on request): {e}")

    logger.info("✅ Data Processing Microservice ready")


@app.on_event("shutdown")
async def shutdown_event():
    """Cleanup on shutdown"""
    logger.info("🛑 Shutting down Data Processing Microservice...")

    try:
        from services.queue_manager import _queue_manager

        if _queue_manager:
            _queue_manager.close()
            logger.info("✅ RabbitMQ connection closed")
    except Exception as e:
        logger.error(f"❌ Error during shutdown: {e}")


# ==================== Run Server ====================

if __name__ == "__main__":
    import uvicorn

    port = int(os.getenv("PORT", 8000))
    host = os.getenv("HOST", "0.0.0.0")

    uvicorn.run(
        "main:app",
        host=host,
        port=port,
        reload=True,  # Set to False in production
        log_level="info",
    )
