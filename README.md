# El-Mostawsaf — Smart Hospital Ecosystem

Graduation project integrating a patient mobile app, doctor/admin web portals, a backend API with Row-Level Security, an AI/wearable processing pipeline, and a BLE medical wearable band.

## Repository Structure

- **`Project/Backend/`** — Node.js & Express REST API (`pg` / PostgreSQL, JWT auth, AES-256-CBC field encryption, Nodemailer, Agora RTC token generation, AI & wearable endpoints).
- **`Project/Database/`** — PostgreSQL/Supabase schema (`New DataBase.sql`), Row-Level Security policies (`RLS.sql`), and database role grants (`permissions_supabase.sql`).
- **`Project/Frontend/`** — Doctor & Admin web portals (HTML, CSS, Bootstrap, JavaScript, Agora Web RTC).
- **`Project/Flutter/`** — Flutter mobile app (Android/iOS/Web/Desktop) and `backend/data-processing-microservice/` (FastAPI + RabbitMQ worker).
- **`Project/Band/`** — ESP32 wearable band firmware (`Band_Code/Band_Code.ino`) with BLE notifications, MAX30105, MAX30205, MPU6050, and offline caching.
- **`DEMO/`** & **`Elmostawsaf Video.mp4`** — System overview and portal/app demo videos.
- **`Term 1/`** & **`Term 2/`** — Graduation project book (PDF & LaTeX sources), A1 poster, presentations, and proposals.

## Environment Setup

Secrets and database dumps are intentionally excluded from version control. Copy the `.env.example` files and fill in your credentials before running locally:

- `Project/Backend/.env.example` → `Project/Backend/.env`
- `Project/Flutter/.env.example` → `Project/Flutter/.env`
- `Project/Flutter/backend/data-processing-microservice/.env.example` → `.env`
