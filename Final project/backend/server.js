
const express = require('express')
const cors = require('cors')
require('dotenv').config()

const app = express()
const PORT = process.env.PORT || 5000

const { getConnection } = require('./db')
const appointmentRoutes = require('./routes/appointmentRoutes')
const dashboardRoutes = require('./routes/dashboardRoutes')
const queueRoutes = require('./routes/queueRoutes')
const authRoutes = require('./routes/authRoutes')
const notificationRoutes = require('./routes/notificationRoutes')
const aiAssistantRoutes = require('./routes/aiAssistantRoutes')


// Middleware
app.use(cors({
  origin: 'http://localhost:5173'
}))

app.use(express.json())

// Welcome route
app.get('/', (req, res) => {
  res.json({
    message: 'DQMS Backend API is running!',
    status: 'success'
  })
})

// Health check route
app.get('/api/health', (req, res) => {
  res.json({
    status: 'OK',
    message: 'DQMS API is healthy'
  })
})


app.get('/api/db-test', async (req, res) => {
  let connection

  try {
    connection = await getConnection()

    const result = await connection.execute(
      `SELECT USER AS CURRENT_USER FROM DUAL`
    )

    res.json({
      status: 'success',
      message: 'Oracle database connected successfully!',
      databaseUser: result.rows[0][0],
    })
  } catch (error) {
    console.error('Oracle connection error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not connect to Oracle database.',
    })
  } finally {
    if (connection) {
      await connection.close()
    }
  }
})

app.use('/api/appointments', appointmentRoutes)
app.use('/api/dashboard', dashboardRoutes)
app.use('/api/queue', queueRoutes)
app.use('/api/auth', authRoutes)
app.use('/api/notifications', notificationRoutes)
app.use('/api/ai-assistant', aiAssistantRoutes)
app.use('/api/users', require('./routes/userRoutes'))


// Start server
app.listen(PORT, () => {
  console.log(`DQMS server running on http://localhost:${PORT}`)
})
