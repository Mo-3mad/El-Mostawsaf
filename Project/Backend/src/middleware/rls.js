// After the auth middleware, the user is in req.user from the JWT
// But if in dev mode and there is no token, it will use the DEV values
function rlsMiddleware(req, res, next) {
  // req.user comes from auth.js middleware
  // We don't need to do anything else
  next();
}

module.exports = rlsMiddleware;