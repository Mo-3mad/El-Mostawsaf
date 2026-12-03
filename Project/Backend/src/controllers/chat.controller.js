const { runWithRLS }     = require('../config/db');
const queries            = require('../queries/chat.queries');
const { success, error } = require('../utils/apiResponse');
const asyncHandler       = require('../middleware/asyncHandler');

// ─── Get Chat Sessions ──────────────────────────────────────
const getSessions = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;

  const sessions = await runWithRLS(userId, role, async (client) => {
    return queries.getUserChatSessions(client);
  });

  return success(res, sessions);
});

// ─── Get Messages For Session ───────────────────────────────
const getMessages = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { sessionId }        = req.params;

  const messages = await runWithRLS(userId, role, async (client) => {
    return queries.getChatSessionMessages(client, sessionId);
  });

  return success(res, messages);
});

// ─── Create Chat Session ────────────────────────────────────
const createSession = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { title, model_used } = req.body;

  const session = await runWithRLS(userId, role, async (client) => {
    return queries.createChatSession(client, userId, title, model_used);
  });

  return success(res, session, 'Chat session initialized', 201);
});

// ─── Send Message ───────────────────────────────────────────
const sendMessage = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { sessionId }        = req.params;
  const { content, message_role = 'user', tokens_used, model_version } = req.body;

  if (!content) {
    return error(res, 'Message content is required', 400);
  }

  // To respect the database RLS insert policy for 'assistant' role,
  // we must run the query under the database 'chatbot' role.
  const rlsRole = message_role === 'assistant' ? 'chatbot' : role;

  const message = await runWithRLS(userId, rlsRole, async (client) => {
    return queries.insertChatMessage(client, {
      session_id: sessionId,
      user_id: userId,
      role: message_role,
      content,
      tokens_used,
      model_version,
    });
  });

  return success(res, message, 'Message sent successfully', 201);
});

// ─── Delete Chat Session ────────────────────────────────────
const deleteSession = asyncHandler(async (req, res) => {
  const { id: userId, role } = req.user;
  const { sessionId }        = req.params;

  const deleted = await runWithRLS(userId, role, async (client) => {
    return queries.deleteChatSession(client, sessionId);
  });

  if (!deleted) {
    return error(res, 'Chat session not found or not authorized to delete', 404);
  }

  return success(res, deleted, 'Chat session deleted successfully');
});

module.exports = {
  getSessions,
  getMessages,
  createSession,
  sendMessage,
  deleteSession,
};

