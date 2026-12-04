const express = require('express')
const router = express.Router()
const crypto = require('crypto')
const oracledb = require('oracledb')

const { getConnection } = require('../db')
const { sessions } = require('../authSession')
const { authenticateToken } = require('../middleware/authMiddleware')

// POST /api/auth/login
router.post('/login', async (req, res) => {
  const { username, password } = req.body

  if (!username || !password) {
    return res.status(400).json({
      status: 'error',
      message: 'Username and password are required.'
    })
  }

  let connection

  try {
    connection = await getConnection()

    // Use the existing Oracle authentication package.
    await connection.execute(
      `BEGIN
         DQMS_AUTH_PKG.LOGIN(:username, :password);
       END;`,
      { username, password }
    )

    // Read the authenticated identity from Oracle.
    const result = await connection.execute(
      `SELECT
         SYS_CONTEXT('DQMS_CTX', 'USER_ID') AS USER_ID,
         SYS_CONTEXT('DQMS_CTX', 'STAFF_ID') AS STAFF_ID,
         SYS_CONTEXT('DQMS_CTX', 'ROLE_ID') AS ROLE_ID
       FROM DUAL`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    const identity = result.rows[0]

    if (!identity.USER_ID || !identity.STAFF_ID || !identity.ROLE_ID) {
      throw new Error('Oracle authentication context was not established.')
    }

    // Generate an unpredictable session token.
    const token = crypto.randomUUID()

    // Keep this exact Oracle connection alive.
    sessions.set(token, {
      connection,
      username,
      staffId: Number(identity.STAFF_ID),
      roleId: Number(identity.ROLE_ID),
      createdAt: Date.now()
    })

    // Ownership of the connection is transferred to the session store.
    connection = null

    res.json({
      status: 'success',
      message: 'Login successful.',
      token,
      user: {
        username,
        staffId: Number(identity.STAFF_ID),
        roleId: Number(identity.ROLE_ID)
      }
    })

  } catch (error) {
    console.error('Login error:', error.message)

    res.status(401).json({
      status: 'error',
      message: 'Login failed. Check your credentials or account status.'
    })

  } finally {
    if (connection) {
      try {
        await connection.close()
      } catch (error) {
        console.error('Connection cleanup error:', error.message)
      }
    }
  }
})
// GET /api/auth/me
router.get('/me', authenticateToken, async (req, res) => {
  try {
    const result = await req.oracleConnection.execute(
      `SELECT
         SYS_CONTEXT('DQMS_CTX', 'USER_ID') AS USER_ID,
         SYS_CONTEXT('DQMS_CTX', 'STAFF_ID') AS STAFF_ID,
         SYS_CONTEXT('DQMS_CTX', 'ROLE_ID') AS ROLE_ID
       FROM DUAL`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      message: 'Authenticated user verified.',
      user: req.user,
      oracleContext: result.rows[0]
    })

  } catch (error) {
    console.error('Authentication verification error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not verify Oracle authentication.'
    })
  }
})
// POST /api/auth/logout
router.post('/logout', authenticateToken, async (req, res) => {
  const token = req.headers.authorization.split(' ')[1]
  const session = sessions.get(token)

  try {
    // Clear the Oracle authentication context.
    await req.oracleConnection.execute(
      `BEGIN
         DQMS_AUTH_PKG.LOGOUT;
       END;`
    )

    // Remove the active session.
    sessions.delete(token)

    // Close the Oracle connection.
    await req.oracleConnection.close()

    res.json({
      status: 'success',
      message: 'Logout successful.'
    })

  } catch (error) {
    console.error('Logout error:', error.message)

    // Still remove the session and release its connection.
    sessions.delete(token)

    try {
      await req.oracleConnection.close()
    } catch (closeError) {
      console.error('Connection cleanup error:', closeError.message)
    }

    res.status(500).json({
      status: 'error',
      message: 'Logout encountered an error.'
    })
  }
})
module.exports = router