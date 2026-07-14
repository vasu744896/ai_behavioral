import React, { createContext, useContext, useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { jwtDecode } from 'jwt-decode';

const AUTH_SERVER_URL = import.meta.env.VITE_AUTH_SERVER_URL ?? 'http://localhost:4000';
const TOKEN_KEY = 'token';

interface User {
  id: string;
  email: string;
}

interface JwtPayload {
  sub: string;
  email: string;
  role: string;
  exp: number;
}

interface AuthContextType {
  user: User | null;
  loading: boolean;
  signIn: (email: string, password: string) => Promise<{ error: string | null }>;
  signUp: (email: string, password: string) => Promise<{ error: string | null }>;
  signOut: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType>({
  user: null,
  loading: true,
  signIn: async () => ({ error: null }),
  signUp: async () => ({ error: null }),
  signOut: async () => {},
});

export const useAuth = () => useContext(AuthContext);

function userFromToken(token: string): User | null {
  try {
    const payload = jwtDecode<JwtPayload>(token);
    if (payload.exp * 1000 < Date.now()) return null;
    return { id: payload.sub, email: payload.email };
  } catch {
    return null;
  }
}

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);

  const ensureAdmin = async (uid: string | undefined) => {
    if (!uid) return;
    await supabase
      .from('admin_profiles')
      .upsert({ user_id: uid, is_admin: true }, { onConflict: 'user_id' });
  };

  useEffect(() => {
    const token = localStorage.getItem(TOKEN_KEY);
    if (token) {
      const u = userFromToken(token);
      if (u) {
        setUser(u);
        ensureAdmin(u.id);
      } else {
        localStorage.removeItem(TOKEN_KEY);
      }
    }
    setLoading(false);
  }, []);

  const handleAuthResponse = async (res: Response): Promise<{ error: string | null }> => {
    const body = await res.json();
    if (!res.ok) {
      return { error: body.error ?? 'Authentication failed.' };
    }
    localStorage.setItem(TOKEN_KEY, body.token);
    const u = userFromToken(body.token);
    setUser(u);
    if (u) await ensureAdmin(u.id);
    return { error: null };
  };

  const signIn = async (email: string, password: string) => {
    try {
      const res = await fetch(`${AUTH_SERVER_URL}/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email, password }),
      });
      return await handleAuthResponse(res);
    } catch {
      return { error: 'Could not reach auth server.' };
    }
  };

  const signUp = async (email: string, password: string) => {
    try {
      const res = await fetch(`${AUTH_SERVER_URL}/signup`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email, password }),
      });
      return await handleAuthResponse(res);
    } catch {
      return { error: 'Could not reach auth server.' };
    }
  };

  const signOut = async () => {
    localStorage.removeItem(TOKEN_KEY);
    setUser(null);
  };

  return (
    <AuthContext.Provider value={{ user, loading, signIn, signUp, signOut }}>
      {children}
    </AuthContext.Provider>
  );
};