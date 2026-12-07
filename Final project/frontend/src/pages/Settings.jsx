
import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'

const API_URL = 'http://localhost:5000/api'

function Settings() {
  const { token } = useAuth()

  const [users, setUsers] = useState([])
  const [availableStaff, setAvailableStaff] = useState([])

  const [form, setForm] = useState({
    staffId: '',
    roleId: '',
    username: '',
    password: ''
  })

  const [resetUser, setResetUser] = useState(null)
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')

  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [savingUserId, setSavingUserId] = useState(null)
  const [resetting, setResetting] = useState(false)

  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')

  const roles = [
    { ROLE_ID: 1, ROLE_NAME: 'Administrator' },
    { ROLE_ID: 2, ROLE_NAME: 'Receptionist' },
    { ROLE_ID: 3, ROLE_NAME: 'Doctor' },
    { ROLE_ID: 4, ROLE_NAME: 'Department Manager' }
  ]

  async function fetchData() {
    setLoading(true)
    setError('')

    try {
      const headers = {
        Authorization: `Bearer ${token}`
      }

      const [usersResponse, staffResponse] = await Promise.all([
        fetch(`${API_URL}/users`, { headers }),
        fetch(`${API_URL}/users/available-staff`, { headers })
      ])

      const usersData = await usersResponse.json()
      const staffData = await staffResponse.json()

      if (!usersResponse.ok) {
        throw new Error(usersData.message || 'Could not load users.')
      }

      if (!staffResponse.ok) {
        throw new Error(staffData.message || 'Could not load available staff.')
      }

      setUsers(usersData.users || [])
      setAvailableStaff(staffData.staff || [])

    } catch (err) {
      setError(err.message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    if (token) {
      fetchData()
    }
  }, [token])

  function handleChange(e) {
    const { name, value } = e.target

    setForm(previous => ({
      ...previous,
      [name]: value
    }))
  }

  async function handleSubmit(e) {
    e.preventDefault()

    setError('')
    setSuccess('')

    if (form.password.length < 8) {
      setError('Password must contain at least 8 characters.')
      return
    }

    setSaving(true)

    try {
      const response = await fetch(`${API_URL}/users`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify(form)
      })

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Could not create account.')
      }

      setSuccess(data.message || 'Account created successfully.')

      setForm({
        staffId: '',
        roleId: '',
        username: '',
        password: ''
      })

      await fetchData()

    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  async function handleAccountStatus(user) {
    const newStatus =
      user.ACCOUNT_STATUS === 'Active' ? 'Disabled' : 'Active'

    const confirmed = window.confirm(
      `Are you sure you want to ${newStatus.toLowerCase()} ${user.USERNAME}?`
    )

    if (!confirmed) return

    setError('')
    setSuccess('')
    setSavingUserId(user.USER_ID)

    try {
      const response = await fetch(
        `${API_URL}/users/${user.USER_ID}/status`,
        {
          method: 'PATCH',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${token}`
          },
          body: JSON.stringify({ status: newStatus })
        }
      )

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Could not update account status.')
      }

      setSuccess(data.message)
      await fetchData()

    } catch (err) {
      setError(err.message)
    } finally {
      setSavingUserId(null)
    }
  }

  async function handleResetPassword(e) {
    e.preventDefault()

    setError('')
    setSuccess('')

    if (newPassword.length < 8) {
      setError('Password must contain at least 8 characters.')
      return
    }

    if (newPassword !== confirmPassword) {
      setError('Passwords do not match.')
      return
    }

    setResetting(true)

    try {
      const response = await fetch(
        `${API_URL}/users/${resetUser.USER_ID}/password`,
        {
          method: 'PATCH',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${token}`
          },
          body: JSON.stringify({ newPassword })
        }
      )

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Could not reset password.')
      }

      setSuccess(data.message)
      setResetUser(null)
      setNewPassword('')
      setConfirmPassword('')

    } catch (err) {
      setError(err.message)
    } finally {
      setResetting(false)
    }
  }

  return (
    <section className="settings-page">

      <div className="settings-header">
        <h2>System Settings</h2>
        <p>Manage system user accounts and access roles.</p>
      </div>

      {error && (
        <div className="settings-message error">{error}</div>
      )}

      {success && (
        <div className="settings-message success">{success}</div>
      )}

      {/* CREATE USER ACCOUNT */}
      <div className="content-card settings-card">
        <h3>Create User Account</h3>
        <p>Register an active staff member as a DQMS system user.</p>

        <form className="settings-form" onSubmit={handleSubmit}>

          <div className="form-group">
            <label>Staff Member</label>
            <select
              name="staffId"
              value={form.staffId}
              onChange={handleChange}
              required
            >
              <option value="">Select staff member</option>

              {availableStaff.map(staff => (
                <option key={staff.STAFF_ID} value={staff.STAFF_ID}>
                  {staff.STAFF_NAME} - {staff.JOB_TITLE}
                </option>
              ))}
            </select>
          </div>

          <div className="form-group">
            <label>System Role</label>
            <select
              name="roleId"
              value={form.roleId}
              onChange={handleChange}
              required
            >
              <option value="">Select role</option>

              {roles.map(role => (
                <option key={role.ROLE_ID} value={role.ROLE_ID}>
                  {role.ROLE_NAME}
                </option>
              ))}
            </select>
          </div>

          <div className="form-group">
            <label>Username</label>
            <input
              type="text"
              name="username"
              value={form.username}
              onChange={handleChange}
              placeholder="Enter username"
              maxLength={50}
              required
            />
          </div>

          <div className="form-group">
            <label>Password</label>
            <input
              type="password"
              name="password"
              value={form.password}
              onChange={handleChange}
              placeholder="Minimum 8 characters"
              minLength={8}
              required
            />
          </div>

          <button type="submit" disabled={saving}>
            {saving ? 'Creating Account...' : 'Create Account'}
          </button>

        </form>
      </div>

      {/* REGISTERED USERS */}
      <div className="content-card settings-card">

        <div className="settings-table-header">
          <div>
            <h3>Registered Users</h3>
            <p>Manage accounts, access status and passwords.</p>
          </div>

          <button type="button" onClick={fetchData}>
            Refresh
          </button>
        </div>

        {loading ? (
          <p>Loading user accounts...</p>
        ) : users.length === 0 ? (
          <p>No registered users found.</p>
        ) : (
          <div className="table-container">
            <table className="settings-table">
              <thead>
                <tr>
                  <th>User ID</th>
                  <th>Username</th>
                  <th>Staff Member</th>
                  <th>Role</th>
                  <th>Status</th>
                  <th>Actions</th>
                </tr>
              </thead>

              <tbody>
                {users.map(user => (
                  <tr key={user.USER_ID}>
                    <td>{user.USER_ID}</td>
                    <td>{user.USERNAME}</td>
                    <td>{user.STAFF_NAME}</td>
                    <td>{user.ROLE_NAME}</td>

                    <td>
                      <span className={`account-status ${user.ACCOUNT_STATUS?.toLowerCase()}`}>
                        {user.ACCOUNT_STATUS}
                      </span>
                    </td>

                    <td className="settings-actions">

                      <button
                        type="button"
                        className="status-action-button"
                        disabled={savingUserId === user.USER_ID}
                        onClick={() => handleAccountStatus(user)}
                      >
                        {savingUserId === user.USER_ID
                          ? 'Updating...'
                          : user.ACCOUNT_STATUS === 'Active'
                            ? 'Deactivate'
                            : 'Activate'}
                      </button>

                      <button
                        type="button"
                        className="reset-action-button"
                        onClick={() => {
                          setResetUser(user)
                          setNewPassword('')
                          setConfirmPassword('')
                          setError('')
                          setSuccess('')
                        }}
                      >
                        Reset Password
                      </button>

                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* RESET PASSWORD FORM */}
      {resetUser && (
        <div className="content-card settings-card reset-password-card">

          <h3>Reset User Password</h3>

          <p>
            Set a new password for <strong>{resetUser.USERNAME}</strong>.
          </p>

          <form
            className="settings-form"
            onSubmit={handleResetPassword}
          >

            <div className="form-group">
              <label>New Password</label>
              <input
                type="password"
                value={newPassword}
                onChange={e => setNewPassword(e.target.value)}
                placeholder="Enter new password"
                minLength={8}
                required
              />
            </div>

            <div className="form-group">
              <label>Confirm New Password</label>
              <input
                type="password"
                value={confirmPassword}
                onChange={e => setConfirmPassword(e.target.value)}
                placeholder="Confirm new password"
                minLength={8}
                required
              />
            </div>

            <div className="reset-form-actions">
              <button type="submit" disabled={resetting}>
                {resetting ? 'Resetting...' : 'Save New Password'}
              </button>

              <button
                type="button"
                className="cancel-reset-button"
                onClick={() => {
                  setResetUser(null)
                  setNewPassword('')
                  setConfirmPassword('')
                }}
              >
                Cancel
              </button>
            </div>

          </form>
        </div>
      )}

    </section>
  )
}

export default Settings
