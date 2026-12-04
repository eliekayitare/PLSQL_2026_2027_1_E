
import { useEffect, useState } from 'react'

function Dashboard() {
  const [stats, setStats] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    const fetchStats = async () => {
      try {
        const response = await fetch(
          'http://localhost:5000/api/dashboard/stats'
        )

        if (!response.ok) {
          throw new Error('Failed to retrieve dashboard statistics')
        }

        const data = await response.json()
        setStats(data.statistics)
      } catch (err) {
        setError(err.message)
      } finally {
        setLoading(false)
      }
    }

    fetchStats()
  }, [])

  if (loading) {
    return <div className="page-content">Loading dashboard...</div>
  }

  if (error) {
    return <div className="page-content error-message">{error}</div>
  }

  const cards = [
    {
      title: 'Total Appointments',
      value: stats.TOTAL_APPOINTMENTS,
    },
    {
      title: 'Confirmed Appointments',
      value: stats.CONFIRMED_APPOINTMENTS,
    },
    {
      title: 'Completed Appointments',
      value: stats.COMPLETED_APPOINTMENTS,
    },
    {
      title: 'Cancelled Appointments',
      value: stats.CANCELLED_APPOINTMENTS,
    },
  ]

  return (
    <div className="page-content">
      <div className="welcome">
        <h2>Dashboard Overview</h2>
        <p>Real-time appointment statistics from your Oracle database.</p>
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
