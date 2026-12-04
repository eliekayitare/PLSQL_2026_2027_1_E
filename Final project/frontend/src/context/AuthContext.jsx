
import { createContext, useContext, useState } from 'react'

const AuthContext = createContext(null)

const API_URL = 'http://localhost:5000/api'

export function AuthProvider({ children }) {
  const [token, setToken] = useState(
    () => sessionStorage.getItem('dqms_token')
  )

  const [user, setUser] = useState(() => {
    const savedUser = sessionStorage.getItem('dqms_user')
    return savedUser ? JSON.parse(savedUser) : null
  })

  async function login(username, password) {
    const response = await fetch(`${API_URL}/auth/login`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({ username, password })
    })

    const data = await response.json()

    if (!response.ok) {
      throw new Error(data.message || 'Login failed.')
    }

    sessionStorage.setItem('dqms_token', data.token)
    sessionStorage.setItem('dqms_user', JSON.stringify(data.user))

    setToken(data.token)
    setUser(data.user)

    return data.user
  }

  async function logout() {
  try {
    if (token) {
      await fetch(`${API_URL}/auth/logout`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`
        }
      })
    }
  } catch (error) {
    console.error('Logout error:', error)
  } finally {
    sessionStorage.removeItem('dqms_token')
    sessionStorage.removeItem('dqms_user')
    setToken(null)
    setUser(null)
  }
}

  return (
    <AuthContext.Provider
      value={{
        token,
        user,
        isAuthenticated: Boolean(token && user),
        login,
        logout
      }}
    >
      {children}
    </AuthContext.Provider>
  )
}

export function useAuth() {
  const context = useContext(AuthContext)

  if (!context) {
    throw new Error('useAuth must be used inside AuthProvider')
  }

  return context
}
