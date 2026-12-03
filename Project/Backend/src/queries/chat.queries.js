const getUserChatSessions = async (client) => {
  // RLS filters this view automatically based on current_user_id
  const sql = `
    SELECT v.session_id, v.title, v.model_used, v.is_archived, v.created_at, 
           v.last_message_at, v.message_count, v.last_message_time
    FROM v_user_chat_sessions v
    JOIN chat_sessions cs ON v.session_id = cs.id
    WHERE cs.is_deleted = false OR cs.is_deleted IS NULL
  `;
  const result = await client.query(sql);
  return result.rows;
};

const getChatSessionMessages = async (client, sessionId) => {
  // RLS filters this view automatically based on current_user_id
  const sql = `
    SELECT id, session_id, user_id, role, content, tokens_used, 
           model_version, created_at
    FROM v_chat_messages_decrypted
    WHERE session_id = $1
    ORDER BY created_at ASC
  `;
  const result = await client.query(sql, [sessionId]);
  return result.rows;
};

const createChatSession = async (client, userId, title, modelUsed = 'GPT-4') => {
  const sql = `
    INSERT INTO chat_sessions (user_id, title, model_used)
    VALUES ($1, $2, $3)
    RETURNING id, user_id, title, model_used, is_archived, created_at
  `;
  const result = await client.query(sql, [userId, title || 'New Chat', modelUsed]);
  return result.rows[0];
};

const insertChatMessage = async (client, data) => {
  const { session_id, user_id, role, content, tokens_used = 0, model_version = '1.0.0' } = data;

  const sql = `
    INSERT INTO chat_messages (session_id, user_id, role, content, tokens_used, model_version)
    VALUES ($1, $2, $3, $4, $5, $6)
    RETURNING id, session_id, user_id, role, tokens_used, model_version, created_at
  `;
  const result = await client.query(sql, [
    session_id,
    user_id,
    role,
    content,
    tokens_used,
    model_version,
  ]);
  return result.rows[0];
};

const deleteChatSession = async (client, sessionId) => {
  const sql = `
    UPDATE chat_sessions
    SET is_deleted = true
    WHERE id = $1
    RETURNING id
  `;
  const result = await client.query(sql, [sessionId]);
  return result.rows[0];
};

module.exports = {
  getUserChatSessions,
  getChatSessionMessages,
  createChatSession,
  insertChatMessage,
  deleteChatSession,
};

