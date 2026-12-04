
const express = require('express')
const router = express.Router()
const { getConnection } = require('../db')
const oracledb = require('oracledb')

const { authenticateToken } = require('../middleware/authMiddleware')

// GET /api/dashboard/stats
router.get('/stats', authenticateToken, async (req, res) => {
  let connection

  try {
    connection = await getConnection()

    const result = await connection.execute(
      `SELECT
          COUNT(*) AS TOTAL_APPOINTMENTS,
          SUM(CASE WHEN UPPER(APPOINTMENT_STATUS) = 'CONFIRMED'
              THEN 1 ELSE 0 END) AS CONFIRMED_APPOINTMENTS,
          SUM(CASE WHEN UPPER(APPOINTMENT_STATUS) = 'COMPLETED'
              THEN 1 ELSE 0 END) AS COMPLETED_APPOINTMENTS,
          SUM(CASE WHEN UPPER(APPOINTMENT_STATUS) = 'CANCELLED'
              THEN 1 ELSE 0 END) AS CANCELLED_APPOINTMENTS
       FROM APPOINTMENTS`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      statistics: result.rows[0]
    })

  } catch (error) {
    console.error('Dashboard API error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve dashboard statistics.'
    })

  } finally {
    if (connection) {
      await connection.close()
    }
  }
})

module.exports = router
