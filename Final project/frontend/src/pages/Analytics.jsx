
import { useEffect, useState } from 'react'

const API_URL = 'http://localhost:8000/api/analytics'

function Analytics() {
  const [appointmentData, setAppointmentData] = useState(null)
  const [queueData, setQueueData] = useState(null)
  const [monthlyData, setMonthlyData] = useState(null)
  const [distributionData, setDistributionData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    const fetchAnalytics = async () => {
      try {
        setLoading(true)
        setError('')

        const [
          appointmentResponse,
          queueResponse,
          monthlyResponse,
          distributionResponse
        ] = await Promise.all([
          fetch(`${API_URL}/appointments`),
          fetch(`${API_URL}/queue`),
          fetch(`${API_URL}/monthly`),
          fetch(`${API_URL}/distribution`)
        ])

        if (
          !appointmentResponse.ok ||
          !queueResponse.ok ||
          !monthlyResponse.ok ||
          !distributionResponse.ok
        ) {
          throw new Error('Failed to retrieve analytics data')
        }

        const appointments = await appointmentResponse.json()
        const queues = await queueResponse.json()
        const monthly = await monthlyResponse.json()
        const distribution = await distributionResponse.json()

        if (
          appointments.error ||
          queues.error ||
          monthly.error ||
          distribution.error
        ) {
          throw new Error(
            appointments.error ||
            queues.error ||
            monthly.error ||
            distribution.error
          )
        }

        setAppointmentData(appointments)
        setQueueData(queues)
        setMonthlyData(monthly)
        setDistributionData(distribution)

      } catch (err) {
        setError(err.message)
      } finally {
        setLoading(false)
      }
    }

    fetchAnalytics()
  }, [])

  const totalAppointments =
    appointmentData?.appointment_status.reduce(
      (total, item) => total + item.total,
      0
    ) || 0

  const getStatusTotal = status =>
    appointmentData?.appointment_status.find(
      item => item.status === status
    )?.total || 0

  if (loading) {
    return (
      <section className="content-card">
        <h2>Analytics and Reports</h2>
        <p>Loading analytics from DQMS...</p>
      </section>
    )
  }

  if (error) {
    return (
      <section className="content-card">
        <h2>Analytics and Reports</h2>
        <p className="analytics-error">{error}</p>
        <p>Check that the Python FastAPI server is running.</p>
      </section>
    )
  }

  return (
    <div className="analytics-page">

      {/* Page Introduction */}
      <section className="content-card">
        <h2>Analytics and Reports</h2>
        <p>
          Real-time analytical data retrieved from the
          DQMS Oracle database through Python FastAPI.
        </p>
      </section>

      {/* Appointment Summary */}
      <section>
        <h2 className="analytics-heading">
          Appointment Overview
        </h2>

        <div className="analytics-summary">
          <div className="analytics-stat-card">
            <h3>Total Appointments</h3>
            <p>{totalAppointments.toLocaleString()}</p>
          </div>

          <div className="analytics-stat-card">
            <h3>Completed</h3>
            <p>{getStatusTotal('Completed').toLocaleString()}</p>
          </div>

          <div className="analytics-stat-card">
            <h3>Confirmed</h3>
            <p>{getStatusTotal('Confirmed').toLocaleString()}</p>
          </div>

          <div className="analytics-stat-card">
            <h3>Cancelled</h3>
            <p>{getStatusTotal('Cancelled').toLocaleString()}</p>
          </div>
        </div>
      </section>

      {/* Appointment Status */}
      <section className="content-card analytics-section">
        <h2>Appointment Status Distribution</h2>

        {appointmentData.appointment_status.map(item => {
          const percentage = totalAppointments
            ? (item.total / totalAppointments) * 100
            : 0

          return (
            <div className="analytics-bar-item" key={item.status}>
              <div className="analytics-bar-label">
                <span>{item.status}</span>
                <span>
                  {item.total.toLocaleString()} (
                  {percentage.toFixed(2)}%)
                </span>
              </div>

              <div className="analytics-bar-track">
                <div
                  className={`analytics-bar-fill ${item.status.toLowerCase()}`}
                  style={{ width: `${percentage}%` }}
                />
              </div>
            </div>
          )
        })}
      </section>

      {/* Department Distribution */}
      <section className="content-card analytics-section">
        <h2>Department Distribution</h2>

        {appointmentData.department_distribution.map(item => {
          const percentage = totalAppointments
            ? (item.total / totalAppointments) * 100
            : 0

          return (
            <div
              className="analytics-bar-item"
              key={item.department}
            >
              <div className="analytics-bar-label">
                <span>{item.department}</span>
                <span>
                  {item.total.toLocaleString()} (
                  {percentage.toFixed(2)}%)
                </span>
              </div>

              <div className="analytics-bar-track">
                <div
                  className="analytics-bar-fill department-fill"
                  style={{ width: `${percentage}%` }}
                />
              </div>
            </div>
          )
        })}
      </section>


      {/* Monthly Appointment Trends */}
      <section className="content-card analytics-section">
        <h2>Monthly Appointment Trends</h2>

        <p className="analytics-description">
          Monthly appointment volume based on recorded
          appointment dates.
        </p>

        <div className="monthly-chart">
          {monthlyData.monthly_trends.map(item => {
            const maximum = Math.max(
              ...monthlyData.monthly_trends.map(
                month => month.total
              )
            )

            const height = (item.total / maximum) * 100

            return (
              <div
                className="monthly-chart-column"
                key={item.month}
                title={`${item.month}: ${item.total.toLocaleString()} appointments`}
              >
                <span className="monthly-chart-value">
                  {item.total.toLocaleString()}
                </span>

                <div className="monthly-chart-bar-area">
                  <div
                    className="monthly-chart-bar"
                    style={{ height: `${height}%` }}
                  />
                </div>

                <span className="monthly-chart-label">
                  {item.month}
                </span>
              </div>
            )
          })}
        </div>
      </section>


{/* Appointments by Weekday */}
<section className="content-card analytics-section">
  <h2>Appointments by Weekday</h2>

  <p className="analytics-description">
    Distribution of appointments across the days
    of the week.
  </p>

  <div className="weekday-chart">
    {distributionData.weekday_distribution.map(item => {
      const maximum = Math.max(
        ...distributionData.weekday_distribution.map(
          day => day.total
        )
      )

      const percentage = (item.total / maximum) * 100

      return (
        <div className="weekday-chart-item" key={item.weekday}>
          <div className="weekday-chart-label">
            <span>{item.weekday}</span>
            <strong>{item.total.toLocaleString()}</strong>
          </div>

          <div className="analytics-bar-track">
            <div
              className="analytics-bar-fill weekday-fill"
              style={{ width: `${percentage}%` }}
            />
          </div>
        </div>
      )
    })}
  </div>
</section>

{/* Appointments by Hour */}
<section className="content-card analytics-section">
  <h2>Appointments by Hour</h2>

  <p className="analytics-description">
    Distribution of appointments according to
    their scheduled appointment hour.
  </p>

  <div className="hourly-chart">
    {distributionData.hourly_distribution.map(item => {
      const maximum = Math.max(
        ...distributionData.hourly_distribution.map(
          hour => hour.total
        )
      )

      const height = (item.total / maximum) * 100

      return (
        <div className="hourly-chart-column" key={item.hour}>
          <span className="hourly-chart-value">
            {item.total.toLocaleString()}
          </span>

          <div className="hourly-chart-bar-area">
            <div
              className="hourly-chart-bar"
              style={{ height: `${height}%` }}
            />
          </div>

          <span className="hourly-chart-label">
            {String(item.hour).padStart(2, '0')}:00
          </span>
        </div>
      )
    })}
  </div>
</section>



      {/* Queue Performance */}
      <section>
        <h2 className="analytics-heading">
          Queue Performance Overview
        </h2>

        <div className="analytics-summary">
          <div className="analytics-stat-card">
            <h3>Total Analyzed Queues</h3>
            <p>{queueData.total_queues}</p>
          </div>

          <div className="analytics-stat-card">
            <h3>Average Waiting Time</h3>
            <p>{queueData.waiting_time.average} min</p>
          </div>

          <div className="analytics-stat-card">
            <h3>Average Service Duration</h3>
            <p>{queueData.service_duration.average} min</p>
          </div>

          <div className="analytics-stat-card">
            <h3>Maximum Waiting Time</h3>
            <p>{queueData.waiting_time.maximum} min</p>
          </div>
        </div>
      </section>

      {/* Waiting Time Chart */}
      <section className="content-card analytics-section">
        <h2>Patient Waiting Time by Queue</h2>

        <p className="analytics-description">
          Waiting time is calculated from patient check-in
          until the patient is called.
        </p>

        <div className="queue-chart">
          {queueData.queues
            .filter(q => q.waiting_minutes !== null)
            .map(q => (
              <div className="queue-chart-item" key={q.queue_id}>
                <div className="queue-chart-label">
                  <span>{q.queue_number} (ID: {q.queue_id})</span>
                  <strong>{q.waiting_minutes.toFixed(2)} min</strong>
                </div>

                <div className="analytics-bar-track">
                  <div
                    className="analytics-bar-fill waiting-fill"
                    style={{
                      width: `${
                        (q.waiting_minutes /
                          Math.max(
                            queueData.waiting_time.maximum,
                            1
                          )) * 100
                      }%`
                    }}
                  />
                </div>
              </div>
            ))}
        </div>
      </section>

      {/* Service Duration Chart */}
      <section className="content-card analytics-section">
        <h2>Service Duration by Queue</h2>

        <p className="analytics-description">
          Service duration is calculated from service start
          until service completion.
        </p>

        <div className="queue-chart">
          {queueData.queues
            .filter(q => q.service_minutes !== null)
            .map(q => (
              <div className="queue-chart-item" key={q.queue_id}>
                <div className="queue-chart-label">
                  <span>{q.queue_number}</span>
                  <strong>{q.service_minutes.toFixed(2)} min</strong>
                </div>

                <div className="analytics-bar-track">
                  <div
                    className="analytics-bar-fill service-fill"
                    style={{
                      width: `${
                        (q.service_minutes /
                          Math.max(
                            queueData.service_duration.maximum,
                            1
                          )) * 100
                      }%`
                    }}
                  />
                </div>
              </div>
            ))}
        </div>
      </section>

      <p className="analytics-note">
        Note: Queue performance statistics use available
        recorded queue events. Historical imported appointment
        records are not treated as live queue measurements.
      </p>

    </div>
  )
}

export default Analytics
