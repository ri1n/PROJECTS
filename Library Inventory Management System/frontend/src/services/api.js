const API_BASE_URL = 'http://localhost:8000/api';

const getAuthHeader = () => {
  const token = localStorage.getItem('access_token');
  return token ? { 'Authorization': `Bearer ${token}` } : {};
};

export const apiRequest = async (endpoint, options = {}) => {
  const url = `${API_BASE_URL}${endpoint}`;
  const config = {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      ...getAuthHeader(),
      ...options.headers,
    },
  };

  try {
    const response = await fetch(url, config);
    const data = await response.json();

    if (response.status === 401) {
      localStorage.removeItem('access_token');
      window.location.href = '/login';
      throw new Error('Session expired');
    }

    return { ok: response.ok, status: response.status, data };
  } catch (error) {
    console.error('API request error:', error);
    throw error;
  }
};

// Inventory functions
export const getBooks = (params = '') => 
  apiRequest(`/inventory/books/${params}`);

export const getCategories = () => 
  apiRequest('/inventory/categories/');

export const getUserProfile = () => 
  apiRequest('/user/profile/');