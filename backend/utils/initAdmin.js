const { pool } = require('../config/database');
const bcrypt = require('bcryptjs');
const { v4: uuidv4 } = require('uuid');

const SUPER_ADMIN_EMAIL = 'mohamed.ahmedmoussa@medime.dev';

async function initAdmin() {
  // Prefer env var for backward compat; fall back to hardcoded email
  const adminEmail = process.env.ADMIN_EMAIL || SUPER_ADMIN_EMAIL;
  const adminPassword = process.env.ADMIN_PASSWORD;

  try {
    const { rows } = await pool.query('SELECT id FROM users WHERE email = $1', [adminEmail]);

    if (rows.length === 0 && adminPassword) {
      const hashedPassword = await bcrypt.hash(adminPassword, 12);
      const adminId = uuidv4();
      await pool.query(
        'INSERT INTO users (id, email, password_hash, role, preferred_language, is_active, is_email_verified) VALUES ($1,$2,$3,$4,$5,true,true)',
        [adminId, adminEmail, hashedPassword, 'admin', 'en']
      );
      await pool.query(
        'INSERT INTO user_profiles (user_id, first_name, last_name) VALUES ($1,$2,$3)',
        [adminId, 'Moussa', 'Mohamed']
      );
      console.log(`✅ Admin created: ${adminEmail}`);
    } else if (rows.length > 0) {
      console.log(`✅ Admin exists: ${adminEmail}`);
    } else {
      console.log('ℹ️  Admin seeded via migration 003_admin_setup.sql');
    }
  } catch (error) {
    console.error('❌ initAdmin error:', error.message);
  }
}

module.exports = { initAdmin, SUPER_ADMIN_EMAIL };
