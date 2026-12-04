
const express = require('express')
const router = express.Router()
const { getConnection } = require('../db')
const oracledb = require('oracledb')

const { authenticateToken } = require('../middleware/authMiddleware')

// GET /api/queue
router.get('/', authenticateToken, async (req, res) => {
  let connection

  try {
    connection = await getConnection()

    const result = await connection.execute(
      `SELECT
          q.QUEUE_ID,
          q.APPOINTMENT_ID,
          q.QUEUE_NUMBER,
          q.QUEUE_DATE,
          q.CHECK_IN_TIME,
          q.CALLED_TIME,
          q.QUEUE_STATUS,
          p.FIRST_NAME AS PATIENT_FIRST_NAME,
          p.LAST_NAME AS PATIENT_LAST_NAME,
          s.SERVICE_NAME
       FROM QUEUE_TICKETS q
       JOIN APPOINTMENTS a
         ON q.APPOINTMENT_ID = a.APPOINTMENT_ID
       JOIN PATIENTS p
         ON a.PATIENT_ID = p.PATIENT_ID
       LEFT JOIN SERVICES s
         ON q.SERVICE_ID = s.SERVICE_ID
       ORDER BY q.QUEUE_DATE DESC, q.QUEUE_NUMBER
        FETCH FIRST 50 ROWS ONLY`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      total: result.rows.length,
      queue: result.rows
    })

  } catch (error) {
    console.error('Queue API error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve queue records.'
    })

  } finally {
    if (connection) {
      await connection.close()
    }
  }
})

// // GET /api/queue/package-info
// // Inspect existing QUEUE_PKG procedure signatures
// router.get('/package-info', async (req, res) => {
//   let connection

//   try {
//     connection = await getConnection()

//     const result = await connection.execute(
//       `SELECT
//           OBJECT_NAME AS PROCEDURE_NAME,
//           OVERLOAD,
//           ARGUMENT_NAME,
//           POSITION,
//           DATA_TYPE,
//           IN_OUT
//        FROM ALL_ARGUMENTS
//        WHERE OWNER = 'DQMS'
//          AND PACKAGE_NAME = 'QUEUE_PKG'
//          AND DATA_LEVEL = 0
//        ORDER BY OBJECT_NAME, OVERLOAD, SEQUENCE`
//     )

//     res.json({
//       status: 'success',
//       package: 'QUEUE_PKG',
//       procedures: result.rows
//     })

//   } catch (error) {
//     console.error('Package inspection error:', error.message)

//     res.status(500).json({
//       status: 'error',
//       message: 'Could not inspect QUEUE_PKG.'
//     })

//   } finally {
//     if (connection) {
//       await connection.close()
//     }
//   }
// })


// router.get('/auth-info', async (req, res) => {
//   let connection

//   try {
//     connection = await getConnection()

//     const result = await connection.execute(
//       `SELECT
//           OBJECT_NAME AS PROCEDURE_NAME,
//           ARGUMENT_NAME,
//           POSITION,
//           DATA_TYPE,
//           IN_OUT
//        FROM ALL_ARGUMENTS
//        WHERE OWNER = 'DQMS'
//          AND PACKAGE_NAME = 'DQMS_AUTH_PKG'
//          AND DATA_LEVEL = 0
//        ORDER BY OBJECT_NAME, SEQUENCE`
//     )

//     res.json({
//       status: 'success',
//       package: 'DQMS_AUTH_PKG',
//       procedures: result.rows
//     })

//   } catch (error) {
//     console.error('Authentication inspection error:', error.message)

//     res.status(500).json({
//       status: 'error',
//       message: 'Could not inspect authentication package.'
//     })

//   } finally {
//     if (connection) {
//       await connection.close()
//     }
//   }
// })

// router.get('/auth-source', async (req, res) => {
//   let connection

//   try {
//     connection = await getConnection()

//     const result = await connection.execute(
//       `SELECT TYPE, LINE, TEXT
//        FROM ALL_SOURCE
//        WHERE OWNER = 'DQMS'
//          AND NAME = 'DQMS_AUTH_PKG'
//          AND TYPE IN ('PACKAGE', 'PACKAGE BODY')
//        ORDER BY TYPE, LINE`
//     )

//     res.json({
//       status: 'success',
//       source: result.rows
//     })

//   } catch (error) {
//     console.error('Auth source inspection error:', error.message)

//     res.status(500).json({
//       status: 'error',
//       message: 'Could not retrieve authentication package source.'
//     })

//   } finally {
//     if (connection) {
//       await connection.close()
//     }
//   }
// })


module.exports = router
