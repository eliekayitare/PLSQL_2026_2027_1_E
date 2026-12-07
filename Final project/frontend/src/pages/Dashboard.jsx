
import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'

function Dashboard() {
  const [stats, setStats] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const { token, user } = useAuth()

  useEffect(() => {
    const fetchStats = async () => {
      try {
        setLoading(true)
        setError('')

        const response = await fetch(
          'http://localhost:5000/api/dashboard/stats',
          {
            headers: {
              Authorization: `Bearer ${token}`
            }
          }
        )

        const data = await response.json()

        if (!response.ok) {
          throw new Error(data.message || 'Failed to retrieve dashboard statistics')
        }

        setStats(data.statistics)
        console.log('Manager dashboard statistics:', data.statistics)
      } catch (err) {
        setError(err.message)
      } finally {
        setLoading(false)
      }
    }

    if (token) fetchStats()
  }, [token])

  if (loading) return <div className="page-content">Loading dashboard...</div>

  if (error) {
    return <div className="page-content error-message">{error}</div>
  }

  const roleId = Number(user?.roleId)

  const roleNames = {
    1: 'Administrator',
    2: 'Receptionist',
    3: 'Doctor',
    4: 'Department Manager'
  }

  const cards = [
    {
      title: 'Total Appointments',
      value: stats.TOTAL_APPOINTMENTS
    },
    {
      title: 'Confirmed Appointments',
      value: stats.CONFIRMED_APPOINTMENTS
    },
    {
      title: 'Waiting Patients',
      value: stats.WAITING_PATIENTS
    },
    {
      title: 'Called Patients',
      value: stats.CALLED_PATIENTS
    },
    {
      title: 'Patients In Service',
      value: stats.IN_SERVICE_PATIENTS
    },
    {
      title: 'Completed Services',
      value: stats.COMPLETED_SERVICES
    }
  ]

  if (roleId === 1) {
    cards.splice(3, 0, {
      title: 'Completed Appointments',
      value: stats.COMPLETED_APPOINTMENTS
    })

    cards.push({
      title: 'Cancelled Appointments',
      value: stats.CANCELLED_APPOINTMENTS
    })
  }

  return (
    <div className="page-content">
      <div className="welcome">
        <h2>{roleNames[roleId]} Dashboard</h2>
        <p>
          Welcome, {user?.username}. Here is your dashboard overview.
        </p>
      </div>

      <div className="stats-grid">
        {cards.map((card) => (
          <div className="stat-card" key={card.title}>
            <h3>{card.title}</h3>
            <p>{Number(card.value || 0).toLocaleString()}</p>
          </div>
        ))}
      </div>
    </div>
  )
}

export default Dashboard
