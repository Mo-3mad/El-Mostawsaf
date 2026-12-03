const { RtcTokenBuilder, RtcRole } = require('agora-access-token');
const { success, error } = require('../utils/apiResponse');
const asyncHandler = require('../middleware/asyncHandler');

/**
 * @desc    Generate a secure RTC token for Agora video calling
 * @route   GET /api/agora/token
 * @access  Protected / Public (depending on requirements, let's keep it flexible)
 */
const generateToken = asyncHandler(async (req, res, next) => {
  const channelName = req.query.channelName;
  let uid = req.query.uid;

  // 1. Validate channel name
  if (!channelName) {
    return res.status(400).json({
      success: false,
      message: 'Channel name is required'
    });
  }

  // 2. Safely load Agora App ID and App Certificate from environment
  const appId = process.env.AGORA_APP_ID;
  const appCertificate = process.env.AGORA_APP_CERTIFICATE;

  if (!appId || !appCertificate) {
    return res.status(500).json({
      success: false,
      message: 'Agora server configuration is missing (APP_ID or APP_CERTIFICATE)'
    });
  }

  // 3. Fallback uid to 0 if missing or not a number (Agora handles 0 as a dynamic uid assignment)
  if (!uid || isNaN(parseInt(uid))) {
    uid = 0;
  } else {
    uid = parseInt(uid);
  }

  // 4. Set role to RTC Role Publisher
  const role = RtcRole.PUBLISHER;

  // 5. Expiration time of 2 hours (7200 seconds)
  const expirationTimeInSeconds = 7200;
  const currentTimestamp = Math.floor(Date.now() / 1000);
  const privilegeExpiredTs = currentTimestamp + expirationTimeInSeconds;

  try {
    // 6. Build the RTC Token securely with Uid
    const token = RtcTokenBuilder.buildTokenWithUid(
      appId,
      appCertificate,
      channelName,
      uid,
      role,
      privilegeExpiredTs
    );

    // 7. Return clean 200 JSON response
    return res.status(200).json({
      success: true,
      appId: appId,
      token: token
    });
  } catch (err) {
    return res.status(500).json({
      success: false,
      message: 'Error generating Agora RTC token',
      error: err.message
    });
  }
});

module.exports = {
  generateToken
};
