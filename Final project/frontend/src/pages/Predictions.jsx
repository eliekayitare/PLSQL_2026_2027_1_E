
import { useEffect, useState } from 'react'

const API_URL = 'http://127.0.0.1:8000/api/predictions/appointments'

function Predictions() {
  const [prediction, setPrediction] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const fetchPredictions = async () => {
    try {
      setLoading(true)
      setError('')

      const response = await fetch(API_URL, { cache: 'no-store' })

      if (!response.ok) {
        throw new Error('Failed to retrieve appointment predictions.')
      }

      const data = await response.json()
      setPrediction(data)

    } catch (err) {
      setError(err.message || 'Something went wrong.')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    fetchPredictions()
  }, [])

  if (loading) {
    return (
      <section className="content-card prediction-page">
        <p>Loading appointment predictions...</p>
      </section>
    )
  }

  if (error) {
    return (
      <section className="content-card prediction-page">
        <h2>Appointment Predictions</h2>
        <p className="prediction-error">{error}</p>
        <button onClick={fetchPredictions}>
          Try Again
        </button>
      </section>
    )
  }

  const forecast = prediction.forecast || []

  const maxValue = Math.max(
    1,
    ...forecast.map(item => item.predicted_appointments)
  )

  return (
    <section className="prediction-page">

      <div className="prediction-header">
        <div>
          <h2>Appointment Demand Predictions</h2>
          <p>
            Forecast of expected appointments for the next seven days,
            generated using Python machine learning.
          </p>
        </div>

        <button
          className="prediction-refresh"
          onClick={fetchPredictions}
          disabled={loading}
        >
          Refresh Predictions
        </button>
      </div>

      <div className="prediction-summary">

        <div className="prediction-card">
          <span>Forecast Period</span>
          <h3>{prediction.forecast_days} Days</h3>
          <p>Upcoming appointment demand</p>
        </div>

        <div className="prediction-card">
          <span>Average Daily Forecast</span>
          <h3>{prediction.average_predicted_appointments}</h3>
          <p>Expected appointments per day</p>
        </div>

        <div className="prediction-card">
          <span>Model MAE</span>
          <h3>{prediction.mae}</h3>
          <p>Historical average absolute error</p>
        </div>

        <div className="prediction-card">
          <span>Historical Data</span>
          <h3>{prediction.historical_days}</h3>
          <p>Days used for model training</p>
        </div>

      </div>


      <div className="prediction-comparison-card">
        <h3>Prediction Model Comparison</h3>
        <p>Comparison based on historical test data using MAE.</p>

        <div className="prediction-comparison-grid">
          {prediction.comparison.map(item => (
            <div className="prediction-model-card" key={item.model}>
              <span>{item.model}</span>

              <h3>{item.mae}</h3>

              <p>Mean Absolute Error (MAE)</p>

              {item.model === prediction.best_model && (
                <span className="prediction-best">
                  Best performing model
                </span>
              )}
            </div>
          ))}
        </div>

        <p className="prediction-winner">
          Best model on test data: <strong>{prediction.best_model}</strong>
        </p>
      </div>


      <div className="prediction-chart-card">

        <div className="prediction-chart-header">
          <div>
            <h3>Seven-Day Appointment Forecast</h3>
            <p>Predicted number of appointments per day</p>
          </div>

          <span className="prediction-model">
            {prediction.model}
          </span>
        </div>

        <div className="prediction-chart">

          {forecast.map(item => {
            const date = new Date(`${item.date}T00:00:00`)

            const formattedDate = date.toLocaleDateString(
              'en-US',
              {
                weekday: 'short',
                month: 'short',
                day: 'numeric'
              }
            )

            const height =
              (item.predicted_appointments / maxValue) * 100

            return (
              <div className="prediction-bar-item" key={item.date}>

                <span className="prediction-bar-value">
                  {item.predicted_appointments}
                </span>

                <div className="prediction-bar-area">
                  <div
                    className="prediction-bar"
                    style={{
                      height: `${height}%`
                    }}
                  />
                </div>

                <span className="prediction-bar-date">
                  {formattedDate}
                </span>

              </div>
            )
          })}

        </div>

      </div>

      <div className="prediction-table-card">
        <h3>Forecast Details</h3>

        <table className="prediction-table">
          <thead>
            <tr>
              <th>Date</th>
              <th>Predicted Appointments</th>
            </tr>
          </thead>

          <tbody>
            {forecast.map(item => (
              <tr key={item.date}>
                <td>{item.date}</td>
                <td>{item.predicted_appointments}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <p className="prediction-note">
        Predictions are estimates based on historical appointment
        patterns. Actual appointment demand may differ.
      </p>

    </section>
  )
}

export default Predictions
