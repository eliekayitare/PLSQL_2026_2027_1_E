
require('dotenv').config()

const oracledb = require('oracledb')
const { getConnection } = require('../db')

async function checkRoles() {
  let connection

  try {
    connection = await getConnection()

    const result = await connection.execute(
      `SELECT * FROM ROLES`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    console.table(result.rows)

  } catch (error) {
    console.error('Error retrieving roles:', error.message)

  } finally {
    if (connection) {
      await connection.close()
    }
  }
}

checkRoles()
