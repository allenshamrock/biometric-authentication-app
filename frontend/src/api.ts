import axios from "axios";

const api = axios.create({
  baseURL: import.meta.env.VITE_API_BASE_URL 
});

// Attaching JWT token to every request if it exists in localStorage
api.interceptors.request.use((config) => {
  const token = localStorage.getItem("token");
  if (token) config.headers.Authorization = `Bearer ${token}`;
  return config;
});

export const authApi = {
  signup: (email: string, password: string) =>
    api.post("/auth/signup", { email, password }),

  login: (email: string, password: string) =>
    api.post("/auth/login", { email, password }),

  biometricLogin: (image_base64: string) =>
    api.post("/auth/biometric/login", { image_base64 }),

  enrollFace: (image_base64: string) =>
    api.post("/auth/biometric/enroll", { image_base64 }),

  getProfile: () => api.get("/auth/users/profile"),
};

export default api;
