const { pool } = require('../config/database');
const bcrypt = require('bcryptjs');
const { v4: uuidv4 } = require('uuid');
const logger = require('./logger');

async function initAdmin() {
  const adminEmail = process.env.ADMIN_EMAIL;
  const adminPassword = process.env.ADMIN_PASSWORD;
  const adminFirstName = process.env.ADMIN_FIRST_NAME || 'Admin';
  const adminLastName = process.env.ADMIN_LAST_NAME || 'User';

  try {
    const { rows } = await pool.query('SELECT id FROM users WHERE email = $1', [adminEmail]);

    if (rows.length === 0 && adminPassword) {
      const hashedPassword = await bcrypt.hash(adminPassword, 12);
      const adminId = uuidv4();
      await pool.query(
        'INSERT INTO users (id, email, password_hash, role, preferred_language, is_active, is_email_verified, is_super_admin) VALUES ($1,$2,$3,$4,$5,true,true,true)',
        [adminId, adminEmail, hashedPassword, 'admin', 'en']
      );
      await pool.query(
        'INSERT INTO user_profiles (user_id, first_name, last_name) VALUES ($1,$2,$3)',
        [adminId, adminFirstName, adminLastName]
      );
      logger.info({ email: adminEmail }, 'Admin created');
    } else if (rows.length > 0) {
      logger.info({ email: adminEmail }, 'Admin exists');
    } else {
      logger.info('Admin seeded via migration 003_admin_setup.sql');
    }
  } catch (error) {
    logger.error({ err: error }, 'initAdmin error');
    throw error;
  }
}

module.exports = { initAdmin };
