#!/usr/bin/env node
'use strict';

/**
 * build.js — assembles nav/footer partials into HTML files.
 *
 * Each HTML file contains marker comments:
 *   <!-- @@partial:name -->  ...content...  <!-- @@/partial:name -->
 *
 * Running `node build.js` replaces the content between those markers
 * with the corresponding file from website/partials/, applying any
 * per-target template variables ({{VAR}}).
 *
 * Usage:
 *   node build.js           — rebuild all targets
 *   node build.js --check   — verify markers exist, don't write
 */

const fs = require('fs');
const path = require('path');

const ROOT = __dirname;
const PARTIALS_DIR = path.join(ROOT, 'website', 'partials');
const CHECK_ONLY = process.argv.includes('--check');

const targets = [
  {
    file: 'website/index.html',
    partials: {
      'nav-index':    { src: 'nav-index.html',    vars: {} },
      'footer-index': { src: 'footer-index.html', vars: {} },
    },
  },
  {
    file: 'website/landing.html',
    partials: {
      'nav-landing': {
        src: 'nav-landing.html',
        vars: {
          NAV_SVG_STROKE: '#2dd4bf',
          NAV_CTA_HREF:   'https://provider.medime.dev/login',
        },
      },
      'footer-landing': { src: 'footer-landing.html', vars: {} },
    },
  },
  {
    file: 'website-provider/landing.html',
    partials: {
      'nav-landing': {
        src: 'nav-landing.html',
        vars: {
          NAV_SVG_STROKE: '#00C9A7',
          NAV_CTA_HREF:   'https://provider.medime.dev',
        },
      },
      'footer-landing': { src: 'footer-landing.html', vars: {} },
    },
  },
];

function applyVars(content, vars) {
  return content.replace(/\{\{(\w+)\}\}/g, (_, k) =>
    Object.prototype.hasOwnProperty.call(vars, k) ? vars[k] : `{{${k}}}`
  );
}

function escapeRegex(str) {
  return str.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function processTarget({ file, partials }) {
  const filePath = path.join(ROOT, file);
  let html = fs.readFileSync(filePath, 'utf8');
  let changed = false;

  for (const [name, { src, vars }] of Object.entries(partials)) {
    const open  = `<!-- @@partial:${name} -->`;
    const close = `<!-- @@/partial:${name} -->`;

    if (!html.includes(open) || !html.includes(close)) {
      console.error(`ERROR: markers for "${name}" not found in ${file}`);
      process.exit(1);
    }

    if (CHECK_ONLY) continue;

    const partialRaw = fs.readFileSync(path.join(PARTIALS_DIR, src), 'utf8');
    const partial    = applyVars(partialRaw.trimEnd(), vars);
    const re = new RegExp(
      `${escapeRegex(open)}[\\s\\S]*?${escapeRegex(close)}`,
      'g'
    );
    const replacement = `${open}\n${partial}\n  ${close}`;
    const next = html.replace(re, replacement);
    if (next !== html) changed = true;
    html = next;
  }

  if (!CHECK_ONLY) {
    fs.writeFileSync(filePath, html, 'utf8');
    console.log(`${changed ? 'Updated' : 'No change'}: ${file}`);
  } else {
    console.log(`OK (markers present): ${file}`);
  }
}

for (const target of targets) {
  processTarget(target);
}

if (!CHECK_ONLY) console.log('\nDone. Run `node build.js --check` to verify markers.');
