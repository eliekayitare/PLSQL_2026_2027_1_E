
const express = require('express')
const router = express.Router()
const oracledb = require('oracledb')

const { authenticateToken } = require('../middleware/authMiddleware')

// GET /api/users
// Administrator: view registered user accounts.
router.get('/', authenticateToken, async (req, res) => {
  try {
    if (Number(req.user.roleId) !== 1) {
      return res.status(403).json({
        status: 'error',
        message: 'Administrator access required.'
      })
    }

    const result = await req.oracleConnection.execute(
      `SELECT
         U.USER_ID,
         U.USERNAME,
         U.STAFF_ID,
         S.FIRST_NAME || ' ' || S.LAST_NAME AS STAFF_NAME,
         U.ROLE_ID,
         R.ROLE_NAME,
         U.ACCOUNT_STATUS
       FROM SYSTEM_USERS U
       JOIN STAFF S ON S.STAFF_ID = U.STAFF_ID
       JOIN ROLES R ON R.ROLE_ID = U.ROLE_ID
       ORDER BY U.USER_ID`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      users: result.rows
    })

  } catch (error) {
    console.error('Fetch users error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve user accounts.'
    })
  }
})

// GET /api/users/available-staff
router.get('/available-staff', authenticateToken, async (req, res) => {
  try {
    if (Number(req.user.roleId) !== 1) {
      return res.status(403).json({
        status: 'error',
        message: 'Administrator access required.'
      })
    }

    const result = await req.oracleConnection.execute(
      `SELECT
         S.STAFF_ID,
         S.FIRST_NAME || ' ' || S.LAST_NAME AS STAFF_NAME,
         S.JOB_TITLE
       FROM STAFF S
       WHERE UPPER(S.EMPLOYMENT_STATUS) = 'ACTIVE'
         AND NOT EXISTS (
           SELECT 1
           FROM SYSTEM_USERS U
           WHERE U.STAFF_ID = S.STAFF_ID
         )
       ORDER BY S.FIRST_NAME, S.LAST_NAME`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      staff: result.rows
    })

  } catch (error) {
    console.error('Available staff error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve available staff.'
    })
  }
})

// POST /api/users
// Administrator: create a new user account.
router.post('/', authenticateToken, async (req, res) => {
  const { staffId, roleId, username, password } = req.body

  if (!staffId || !roleId || !username || !password) {
    return res.status(400).json({
      status: 'error',
      message: 'Staff, role, username and password are required.'
    })
  }

  try {
    if (Number(req.user.roleId) !== 1) {
      return res.status(403).json({
        status: 'error',
        message: 'Administrator access required.'
      })
    }

    await req.oracleConnection.execute(
      `BEGIN
         DQMS_AUTH_PKG.CREATE_USER(
           P_STAFF_ID => :staffId,
           P_ROLE_ID  => :roleId,
           P_USERNAME => :username,
           P_PASSWORD => :password
         );
       END;`,
      {
        staffId: Number(staffId),
        roleId: Number(roleId),
        username: username.trim(),
        password
      },
      { autoCommit: true }
    )

    res.status(201).json({
      status: 'success',
      message: 'User account created successfully.'
    })

  } catch (error) {
    console.error('Create user error:', error.message)

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})


// PATCH /api/users/:id/status
router.patch('/:id/status', authenticateToken, async (req, res) => {
  const userId = Number(req.params.id)
  const { status } = req.body

  if (Number(req.user.roleId) !== 1) {
    return res.status(403).json({
      status: 'error',
      message: 'Administrator access required.'
    })
  }

  if (!Number.isInteger(userId) || userId <= 0 ||
      !['Active', 'Disabled'].includes(status)) {
    return res.status(400).json({
      status: 'error',
      message: 'Invalid user ID or account status.'
    })
  }

  try {
    await req.oracleConnection.execute(
      `BEGIN
         DQMS_AUTH_PKG.SET_ACCOUNT_STATUS(
           P_USER_ID => :userId,
           P_STATUS  => :status
         );
       END;`,
      { userId, status },
      { autoCommit: true }
    )

    res.json({
      status: 'success',
      message: `Account ${status.toLowerCase()} successfully.`
    })

  } catch (error) {
    console.error('Account status error:', error.message)

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})


// PATCH /api/users/:id/password
router.patch('/:id/password', authenticateToken, async (req, res) => {
  const userId = Number(req.params.id)
  const { newPassword } = req.body

  if (Number(req.user.roleId) !== 1) {
    return res.status(403).json({
      status: 'error',
      message: 'Administrator access required.'
    })
  }

  if (!Number.isInteger(userId) || userId <= 0 ||
      typeof newPassword !== 'string' || newPassword.length < 8) {
    return res.status(400).json({
      status: 'error',
      message: 'A valid user ID and password of at least 8 characters are required.'
    })
  }

  try {
    await req.oracleConnection.execute(
      `BEGIN
         DQMS_AUTH_PKG.RESET_USER_PASSWORD(
           P_USER_ID => :userId,
           P_NEW_PASSWORD => :newPassword
         );
       END;`,
      { userId, newPassword },
      { autoCommit: true }
    )

    res.json({
      status: 'success',
      message: 'User password reset successfully.'
    })

  } catch (error) {
    console.error('Password reset error:', error.message)

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})


module.exports = router
