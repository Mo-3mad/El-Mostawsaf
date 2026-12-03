const jwt = require('jsonwebtoken');
const { error } = require('../utils/apiResponse');
const { query } = require('../config/db');

async function authMiddleware(req, res, next) {
  const authHeader = req.headers['authorization'];
  const token      = authHeader && authHeader.split(' ')[1]; // Bearer TOKEN

  if (!token) {
    return error(res, 'Access denied — no token provided', 401);
  }

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    // Check if the user still exists and is not deleted/deactivated
    const result = await query(
      'SELECT id, role, email, is_deleted, is_active FROM users WHERE id = $1',
      [decoded.id]
    );

    if (result.rows.length === 0) {
      return error(res, 'Account no longer exists', 403);
    }

    const user = result.rows[0];

    if (user.is_deleted) {
      return error(res, 'Account has been deleted', 403);
    }

    if (user.is_active === false) {
      return error(res, 'Account has been deactivated', 403);
    }

    req.user = {
      id:    decoded.id,
      role:  user.role,
      email: user.email,
    };
    next();
  } catch (err) {
    if (err.name === 'JsonWebTokenError' || err.name === 'TokenExpiredError') {
      return error(res, 'Invalid or expired token', 403);
    }
    return error(res, 'Authentication error: ' + err.message, 500);
  }
}

module.exports = authMiddleware;