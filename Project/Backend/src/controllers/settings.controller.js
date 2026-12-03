const { runWithRLS }       = require('../config/db');
const queries              = require('../queries/settings.queries');
const { success, error }   = require('../utils/apiResponse');
const asyncHandler         = require('../middleware/asyncHandler');
const bcrypt               = require('bcryptjs');

// GET /api/settings/profile
const getProfile = asyncHandler(async (req, res) => {
  const { id, role } = req.user;

  const profile = await runWithRLS(id, role, async (client) => {
    return queries.getProfile(client, id);
  });

  if (!profile) return error(res, 'User not found', 404);
  return success(res, profile);
});

// PUT /api/settings/profile
const updateProfile = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const { full_name, phone, date_of_birth, profile_photo, bio, career_start_date, consultation_fee, clinic_address } = req.body;

  if (!full_name && !phone && !date_of_birth && profile_photo === undefined && !bio && !career_start_date && !consultation_fee && !clinic_address) {
    return error(res, 'At least one field is required', 400);
  }

  await runWithRLS(id, role, async (client) => {
    return queries.updateProfile(client, id, { full_name, phone, date_of_birth, profile_photo, bio, career_start_date, consultation_fee, clinic_address, role });
  });

  // Get the updated profile
  const updated = await runWithRLS(id, role, async (client) => {
    return queries.getProfile(client, id);
  });

  return success(res, updated, 'Profile updated successfully');
});

// PUT /api/settings/password
const updatePassword = asyncHandler(async (req, res) => {
  const { id, role } = req.user;
  const { current_password, new_password } = req.body;

  if (!current_password || !new_password) {
    return error(res, 'Current and new password are required', 400);
  }

  await runWithRLS(id, role, async (client) => {
    const user = await client.query('SELECT password_hash FROM users WHERE id = $1', [id]);
    if (!user.rows[0]) throw new Error('User not found');
    
    const isValid = await bcrypt.compare(current_password, user.rows[0].password_hash);
    if (!isValid) throw new Error('Invalid current password');

    const salt = await bcrypt.genSalt(10);
    const hashedPassword = await bcrypt.hash(new_password, salt);

    await queries.updatePassword(client, id, hashedPassword);
  });

  return success(res, null, 'Password updated successfully');
});

// GET /api/settings/activity
const getRecentActivity = asyncHandler(async (req, res) => {
  const { id, role } = req.user;

  const activity = await runWithRLS(id, role, async (client) => {
    return queries.getRecentActivity(client, id);
  });

  const formatted = activity.map((a) => ({
    table:     a.table_name,
    operation: a.operation,
    time:      a.changed_at,
    data:      a.row_data,
  }));

  return success(res, formatted);
});

// GET /api/settings/specializations
const getSpecializations = asyncHandler(async (req, res) => {
  const { id, role } = req.user;

  const specs = await runWithRLS(id, role, async (client) => {
    return queries.getSpecializations(client);
  });

  return success(res, specs);
});

// DELETE /api/settings/account
const deleteAccount = asyncHandler(async (req, res) => {
  const { id, role } = req.user;

  const deleted = await runWithRLS(id, role, async (client) => {
    return queries.softDeleteUser(client, id);
  });

  if (!deleted) return error(res, 'User not found', 404);
  return success(res, null, 'Account deleted successfully');
});

module.exports = { getProfile, updateProfile, updatePassword, getRecentActivity, getSpecializations, deleteAccount };