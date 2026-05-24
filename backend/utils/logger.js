'use strict';

const pino = require('pino');

const isProduction = process.env.NODE_ENV === 'production';
const isTest = process.env.NODE_ENV === 'test';

const logger = pino(
  {
    level: isProduction ? 'info' : 'debug',
    // Suppress all output during tests to keep test output clean
    enabled: !isTest,
  },
  isProduction
    ? undefined
    : pino.transport({
        target: 'pino-pretty',
        options: {
          colorize: true,
          translateTime: 'SYS:standard',
          ignore: 'pid,hostname',
        },
      })
);

module.exports = logger;
