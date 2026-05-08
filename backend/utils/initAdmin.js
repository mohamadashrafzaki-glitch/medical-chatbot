const { pool } = require('../config/database');
const bcrypt = require('bcryptjs');
const { v4: uuidv4 } = require('uuid');

async function initAdmin() {
  const adminEmail = process.env.ADMIN_EMAIL;
  const adminPassword = process.env.ADMIN_PASSWORD;

  if (!adminEmail || !adminPassword) {
    console.log('⚠️ ADMIN_EMAIL or ADMIN_PASSWORD not set in environment. Skipping admin initialization.');
    return;
  }

  try {
    const { rows } = await pool.query('SELECT id FROM users WHERE email = $1', [adminEmail]);
    
    if (rows.length === 0) {
      const hashedPassword = await bcrypt.hash(adminPassword, 12);
      const adminId = uuidv4();
      
      await pool.query(
        'INSERT INTO users (id, email, password_hash, role, preferred_language) VALUES ($1, $2, $3, $4, $5)',
        [adminId, adminEmail, hashedPassword, 'admin', 'en']
      );
      
      await pool.query(
        'INSERT INTO user_profiles (user_id, first_name, last_name, phone, city, country) VALUES ($1, $2, $3, $4, $5, $6)',
        [adminId, 'System', 'Admin', '+0000000000', 'Unknown', 'Unknown']
      );
      
      console.log(`✅ Admin user created successfully: ${adminEmail}`);
    } else {
      // Update password just in case it was changed in .env
      const hashedPassword = await bcrypt.hash(adminPassword, 12);
      await pool.query('UPDATE users SET password_hash = $1 WHERE email = $2', [hashedPassword, adminEmail]);
      console.log(`✅ Admin user already exists. Password synchronized with environment.`);
    }
  } catch (error) {
    console.error('❌ Failed to initialize admin user:', error.message);
  }
}

module.exports = { initAdmin };
