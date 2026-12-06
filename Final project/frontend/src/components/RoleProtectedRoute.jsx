
import { Navigate } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'

function RoleProtectedRoute({ allowedRoles, children }) {
  const { user } = useAuth()

  const roleId = Number(user?.roleId)

  if (!allowedRoles.includes(roleId)) {
    return <Navigate to="/" replace />
  }

  return children
}

export default RoleProtectedRoute
