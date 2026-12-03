const API_BASE = 'https://el-mostawsaf-backend.vercel.app/api';

(async function() {
    if (window.location.href.includes('maintenance.html')) return;
    
    try {
        const res = await fetch('https://el-mostawsaf-backend.vercel.app/api/settings/public');
        const data = await res.json();
        if (data.success) {
            const settings = JSON.parse(localStorage.getItem('system_settings') || '{}');
            data.data.forEach(s => settings[s.key] = (s.value === 'true' || s.value === true));
            localStorage.setItem('system_settings', JSON.stringify(settings));
            if (settings['maintenance_mode_enabled']) {
                window.location.href = 'maintenance.html';
            }
        }
    } catch(e) {}
})();

async function apiFetch(endpoint, options = {}) {
    const token = localStorage.getItem('token');

    try {
        const response = await fetch(`${API_BASE}${endpoint}`, {
            headers: {
                'Content-Type': 'application/json',
                // ✅ Sends token automatically on every request
                ...(token && { 'Authorization': `Bearer ${token}` }),
                ...options.headers,
            },
            ...options,
        });

        // If the token expired -> redirect to login
        if (response.status === 401 || response.status === 403) {
            localStorage.clear();
            window.location.href = 'doctor-login.html';
            return;
        }

        const data = await response.json();
        if (!response.ok) throw new Error(data.message || 'API Error');
        return data;

    } catch (err) {
        console.error(`API Error [${endpoint}]:`, err.message);
        throw err;
    }
}

const api = {

    // Medical Records
getRecords:      (params = '') => apiFetch(`/records?${params}`),
getRecordStats:  () => apiFetch('/records/stats'),
getRecord:       (id) => apiFetch(`/records/${id}`),
createRecord:    (data) => apiFetch('/records', { method: 'POST', body: JSON.stringify(data) }),
updateRecord:    (id, data) => apiFetch(`/records/${id}`, { method: 'PUT', body: JSON.stringify(data) }),
deleteRecord:    (id) => apiFetch(`/records/${id}`, { method: 'DELETE' }),
    // Dashboard
    getStats:           () => apiFetch('/dashboard/stats'),
    getRecentPatients:  () => apiFetch('/dashboard/patients/recent'),
    getTodayAppts:      () => apiFetch('/dashboard/appointments/today'),
    getDeptStats:       () => apiFetch('/dashboard/stats/department'),

    // Appointments
    getAppointments:    (params = '') => apiFetch(`/appointments?${params}`),
    createAppointment:  (data) => apiFetch('/appointments', { method: 'POST', body: JSON.stringify(data) }),
    updateApptStatus:   (id, status) => apiFetch(`/appointments/${id}/status`, { method: 'PATCH', body: JSON.stringify({ status }) }),
    cancelAppointment:  (id) => apiFetch(`/appointments/${id}`, { method: 'DELETE' }),

    // Settings
    getProfile:         () => apiFetch('/settings/profile'),
    updateProfile:      (data) => apiFetch('/settings/profile', { method: 'PUT', body: JSON.stringify(data) }),
    getActivity:        () => apiFetch('/settings/activity'),
    getSpecializations: () => apiFetch('/settings/specializations'),
    deleteAccount:      () => apiFetch('/settings/account', { method: 'DELETE' }),
    getSystemSetting:   (key, defaultVal = true) => {
        const settings = JSON.parse(localStorage.getItem('system_settings') || 'null');
        if (settings === null) return defaultVal;
        return settings[key] !== undefined ? settings[key] : defaultVal;
    },

    // Notifications
    getNotifications:   () => apiFetch('/notifications'),
    markRead:           (id) => apiFetch(`/notifications/${id}/read`, { method: 'PATCH' }),
    markAllRead:        () => apiFetch('/notifications/read-all', { method: 'PATCH' }),

    // Patients
    getPatients:        (search = '') => apiFetch(`/patients?search=${search}`),
    getPatientDetails:  (id) => apiFetch(`/patients/${id}`),

    // Auth
    login:              (data) => apiFetch('/auth/login', { method: 'POST', body: JSON.stringify(data) }),
    getMe:              () => apiFetch('/auth/me'),
    logout:             () => { localStorage.clear(); window.location.href = 'doctor-login.html'; },
};