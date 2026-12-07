
const express = require('express')
const router = express.Router()
const { authenticateToken } = require('../middleware/authMiddleware')

router.get('/', authenticateToken, async (req, res) => {
  try {
    const connection = req.oracleConnection
    const staffId = req.user.staffId

    const result = await connection.execute(
      `SELECT
          NOTIFICATION_ID,
          NOTIFICATION_TYPE,
          NOTIFICATION_MESSAGE,
          NOTIFICATION_TIME,
          QUEUE_ID,
          QUEUE_NUMBER,
          PATIENT_NAME,
          ACTION_BY_STAFF,
          QUEUE_STATUS,
          REMARKS
       FROM DQMS_USER_NOTIFICATIONS_V
       WHERE RECIPIENT_STAFF_ID = :staffId
       ORDER BY NOTIFICATION_TIME DESC
       FETCH FIRST 50 ROWS ONLY`,
      { staffId },
      { outFormat: require('oracledb').OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      notifications: result.rows
    })
  } catch (error) {
    console.error('Notification API error:', error)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve notifications.'
    })
  }
})

module.exports = router
