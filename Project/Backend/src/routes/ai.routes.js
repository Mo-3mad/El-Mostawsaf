const express = require('express');
const router = express.Router();
const axios = require('axios');

const MODAL_AI_URL = 'https://abdoabdotarek7523--el-mostawsaf-run-app.modal.run';

// 🌟 Secure function to forward headers completely (forwards session_id and Content-Type as received from Flutter)
const getCleanHeaders = (req) => {
  const headers = {};
  if (req.headers['authorization']) {
    headers['Authorization'] = req.headers['authorization'];
  }
  if (req.headers['content-type']) {
    headers['Content-Type'] = req.headers['content-type'];
  }
  if (process.env.AI_API_KEY) {
    headers['X-API-Key'] = process.env.AI_API_KEY; // Security key for the unified FastAPI
  }
  return headers;
};

// ==========================================
// 1. Main chat and memory route (Safe Chat Proxy with Headers)
// ==========================================
router.post('/chat', async (req, res, next) => {
  try {
    // 🎯 The magic here: we pass req.body and guarantee passing getCleanHeaders so Python intercepts the session_id immediately
    const response = await axios.post(`${MODAL_AI_URL}/api/chat`, req.body, {
      headers: getCleanHeaders(req),
      timeout: 420000 // 7 minutes
    });
    return res.status(response.status).json(response.data);
  } catch (error) {
    if (error.response) return res.status(error.response.status).json(error.response.data);
    next(error);
  }
});

// ==========================================
// 2. PDF upload and analysis route (Pure Multipart Proxy)
// ==========================================
router.post('/upload', async (req, res, next) => {
  try {
    const chunks = [];
    for await (const chunk of req) {
      chunks.push(chunk);
    }
    const buffer = Buffer.concat(chunks);

    const response = await axios.post(`${MODAL_AI_URL}/api/upload`, buffer, {
      headers: getCleanHeaders(req),
      timeout: 420000,
      maxContentLength: Infinity,
      maxBodyLength: Infinity
    });
    return res.status(response.status).json(response.data);
  } catch (error) {
    if (error.response) return res.status(error.response.status).json(error.response.data);
    next(error);
  }
});

// ==========================================
// 3. Image upload and analysis route (Pure Multipart Proxy)
// ==========================================
router.post('/vision/analyze', async (req, res, next) => {
  try {
    const chunks = [];
    for await (const chunk of req) {
      chunks.push(chunk);
    }
    const buffer = Buffer.concat(chunks);

    const response = await axios.post(`${MODAL_AI_URL}/api/vision/analyze`, buffer, {
      headers: getCleanHeaders(req),
      timeout: 420000,
      maxContentLength: Infinity,
      maxBodyLength: Infinity
    });
    return res.status(response.status).json(response.data);
  } catch (error) {
    if (error.response) return res.status(error.response.status).json(error.response.data);
    next(error);
  }
});

// ==========================================
// 4. Memory clearing route
// ==========================================
router.post('/clear-memory', async (req, res, next) => {
  try {
    const response = await axios.post(`${MODAL_AI_URL}/api/clear-memory`, req.body, {
      headers: getCleanHeaders(req),
      timeout: 60000
    });
    return res.status(response.status).json(response.data);
  } catch (error) {
    if (error.response) return res.status(error.response.status).json(error.response.data);
    next(error);
  }
});

// ==========================================
// 5. Smart band and Overview routes
// ==========================================
router.get('/wearable/daily-analysis/:session_id', async (req, res, next) => {
  try {
    const { session_id } = req.params;
    const response = await axios.get(`${MODAL_AI_URL}/api/wearable/daily-analysis/${session_id}`, {
      headers: getCleanHeaders(req)
    });
    return res.status(response.status).json(response.data);
  } catch (error) {
    if (error.response) return res.status(error.response.status).json(error.response.data);
    next(error);
  }
});

router.post('/wearable/data/batch', async (req, res, next) => {
  try {
    const response = await axios.post(`${MODAL_AI_URL}/api/wearable/data/batch`, req.body, {
      headers: getCleanHeaders(req),
      timeout: 120000
    });
    return res.status(response.status).json(response.data);
  } catch (error) {
    if (error.response) return res.status(error.response.status).json(error.response.data);
    next(error);
  }
});

module.exports = router;