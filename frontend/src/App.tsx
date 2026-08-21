import { useState } from "react";
import { authApi } from "./api";
import { useWebcam } from "./hooks/useWebcam";

type View =
  | "home"
  | "signup"
  | "login"
  | "biometric-login"
  | "dashboard"
  | "enroll";

export default function App() {
  const [view, setView] = useState<View>("home");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [message, setMessage] = useState("");
  const [profile, setProfile] = useState<any>(null);

  const { videoRef, streaming, startCamera, capturePhoto } = useWebcam();

  const getErrorMessage = (e: any, fallback: string): string => {
    const detail = e.response?.data?.detail;
    if (typeof detail === "string") return detail;
    if (Array.isArray(detail)) return detail.map((d: any) => d.msg).join(", ");
    return fallback;
  };

  const handleSignup = async () => {
    try {
      const { data } = await authApi.signup(email, password);
      localStorage.setItem("token", data.access_token);
      await loadProfile();
      setMessage("Signed up! Now let's enroll your face.");
      setView("enroll");
    } catch (e: any) {
      setMessage(getErrorMessage(e, "Signup failed"));
    }
  };

  const handleLogin = async () => {
    try {
      const { data } = await authApi.login(email, password);
      localStorage.setItem("token", data.access_token);
      await loadProfile();
      setView("dashboard");
    } catch (e: any) {
      setMessage(getErrorMessage(e, "Login failed"));
    }
  };

  const handleBiometricLogin = async () => {
    if (!streaming) {
      await startCamera();
      return;
    }

    try {
      const image = capturePhoto();
      const { data } = await authApi.biometricLogin(image);

      localStorage.setItem("token", data.access_token);

      setMessage(
        `Welcome back, ${data.email}! (${data.confidence.toFixed(1)}% match)`,
      );

      await loadProfile();
      setView("dashboard");
    } catch (e: any) {
      setMessage(e.response?.data?.detail || "Face not recognised");
    }
  };

  const handleEnrollFace = async () => {
    if (!streaming) {
      await startCamera();
      return;
    }

    try {
      const image = capturePhoto();
      await authApi.enrollFace(image);

      setMessage("Face enrolled! You can now log in with your face.");
      await loadProfile();
      setView("dashboard");
    } catch (e: any) {
      setMessage(e.response?.data?.detail || "Enrollment failed");
    }
  };

  const loadProfile = async () => {
    const { data } = await authApi.getProfile();
    setProfile(data);
  };

  return (
    <div className="max-w-md mx-auto mt-16 px-5 font-sans">
      <h1 className="text-4xl font-bold text-center mb-6"> Face Login App</h1>

      {message && (
        <p className="bg-gray-100 p-3 rounded-lg mb-6 border border-gray-200">
          {message}
        </p>
      )}

      {view === "home" && (
        <div className="flex flex-col gap-3">
          <button
            className="bg-blue-600 text-white px-4 py-2 rounded-lg hover:bg-blue-700 transition"
            onClick={() => setView("signup")}
          >
            Create Account
          </button>

          <button
            className="bg-green-600 text-white px-4 py-2 rounded-lg hover:bg-green-700 transition"
            onClick={() => setView("login")}
          >
            Login with Password
          </button>

          <button
            className="bg-purple-600 text-white px-4 py-2 rounded-lg hover:bg-purple-700 transition"
            onClick={() => setView("biometric-login")}
          >
            Login with Face
          </button>
        </div>
      )}

      {(view === "signup" || view === "login") && (
        <div className="flex flex-col gap-3">
          <input
            className="border border-gray-300 rounded-lg px-4 py-2 focus:outline-none focus:ring-2 focus:ring-blue-500"
            placeholder="Email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />

          <input
            className="border border-gray-300 rounded-lg px-4 py-2 focus:outline-none focus:ring-2 focus:ring-blue-500"
            placeholder="Password"
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
          />

          <button
            className="bg-blue-600 text-white px-4 py-2 rounded-lg hover:bg-blue-700 transition"
            onClick={view === "signup" ? handleSignup : handleLogin}
          >
            {view === "signup" ? "Sign Up" : "Login"}
          </button>

          <button
            className="border border-gray-300 px-4 py-2 rounded-lg hover:bg-gray-100 transition"
            onClick={() => setView("home")}
          >
            Back
          </button>
        </div>
      )}

      {(view === "biometric-login" || view === "enroll") && (
        <div className="flex flex-col gap-4">
          <video
            ref={videoRef}
            className="w-full rounded-lg border border-gray-200 shadow-sm"
          />

          <button
            className="bg-indigo-600 text-white px-4 py-2 rounded-lg hover:bg-indigo-700 transition"
            onClick={
              view === "biometric-login"
                ? handleBiometricLogin
                : handleEnrollFace
            }
          >
            {!streaming
              ? "Start Camera"
              : view === "biometric-login"
                ? "Capture & Login"
                : "Capture & Enroll"}
          </button>

          <button
            className="border border-gray-300 px-4 py-2 rounded-lg hover:bg-gray-100 transition"
            onClick={() => setView("home")}
          >
            Back
          </button>
        </div>
      )}

      {view === "dashboard" && profile && (
        <div className="bg-white shadow-md rounded-xl p-6 mt-4 border border-gray-100">
          <h2 className="text-2xl font-semibold mb-4">
            Welcome, {profile.email}
          </h2>

          <p className="mb-4">
            Face enrolled:{" "}
            {profile.face_enrolled ? (
              <span className="text-green-600 font-medium"> Yes</span>
            ) : (
              <span className="text-red-600 font-medium"> No</span>
            )}
          </p>

          {!profile.face_enrolled && (
            <button
              className="w-full bg-yellow-500 text-white px-4 py-2 rounded-lg hover:bg-yellow-600 transition mb-3"
              onClick={() => setView("enroll")}
            >
              Enroll Your Face
            </button>
          )}

          <button
            className="w-full bg-red-500 text-white px-4 py-2 rounded-lg hover:bg-red-600 transition"
            onClick={() => {
              localStorage.removeItem("token");
              setView("home");
              setProfile(null);
            }}
          >
            Logout
          </button>
        </div>
      )}
    </div>
  );
}
