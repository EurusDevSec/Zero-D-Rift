// PreToolUse guard for rules that have no exception. It catches mistakes, not deliberate evasion.
// Claude Code sends the tool call as JSON on stdin. No output means "no opinion".
// Adapted from a guard used in a sibling project. Teardown (terraform destroy, down scripts) is never blocked here.
'use strict';
const fs = require('fs');
const path = require('path');

const FROZEN = ['experiments/runs/campaign-v1', 'experiments/analysis/campaign-v1'];
const FOOTER = /generated (with|by)\W{0,3}(claude|codex)/i;

// Split a shell command into simple commands. Heredoc bodies are text, not commands.
function commands(text) {
  const body = text.replace(/<<-?\s*(['"]?)(\w+)\1([^\n]*)\n[\s\S]*?\n[ \t]*\2(?=\s|$)/g, '$3');
  const out = [[]];
  let word = null, quote = null;
  const endWord = () => { if (word !== null) { out[out.length - 1].push(word); word = null; } };
  for (const c of body) {
    if (quote) {
      if (c === quote) quote = null; else word += c;
    } else if (c === '"' || c === "'") {
      quote = c; if (word === null) word = '';
    } else if (/[;&|()\n]/.test(c)) {
      endWord(); out.push([]);
    } else if (/\s/.test(c)) {
      endWord();
    } else {
      word = (word === null ? '' : word) + c;
    }
  }
  endWord();
  return out.map(w => { while (w.length && /^\w+=/.test(w[0])) w.shift(); return w; }).filter(w => w.length);
}

const shortFlag = (args, letter) => args.some(a => /^-[a-zA-Z]+$/.test(a) && a.includes(letter));

function git(words) {
  let i = 1;
  while (i < words.length && words[i].startsWith('-')) i += /^(-C|-c|--git-dir|--work-tree)$/.test(words[i]) ? 2 : 1;
  const sub = words[i], args = words.slice(i + 1);
  if (sub === 'add') {
    if (args.includes('--force') || shortFlag(args, 'f')) return 'git add -f can publish an ignored file. Stage exact paths without -f.';
    if (args.some(a => /^(\.|\.\/|--all|\*|:\/)$/.test(a)) || shortFlag(args, 'A')) return 'git add of everything is not allowed (AGENTS.md section 6). Stage exact paths.';
  }
  if (sub === 'push') {
    if (args.some(a => /^--force/.test(a) || /^\+/.test(a)) || shortFlag(args, 'f')) return 'Force push is not allowed.';
    if (args.some(a => /^([^:]*:)?(refs\/heads\/)?main$/.test(a))) return 'No direct push to main (AGENTS.md section 6). Open a pull request.';
  }
  if (sub === 'reset' && args.includes('--hard')) return 'git reset --hard discards uncommitted work. Use a reversible way.';
  if (sub === 'clean' && (args.includes('--force') || shortFlag(args, 'f'))) return 'git clean deletes untracked owner files (docs/thesis, pilot runs).';
  if ((sub === 'checkout' || sub === 'restore') && args.some(a => a === '.' || a === './')) return 'This discards all uncommitted work. Name the exact files.';
  return null;
}

function checkCommand(text) {
  let ask = null;
  for (const words of commands(text)) {
    const name = path.basename(words[0].replace(/\\/g, '/')).replace(/\.exe$/i, '');
    const reason = name === 'git' ? git(words) : null;
    if (reason) return { decision: 'deny', reason };
    if (name === 'terraform' && words.slice(1).find(a => !a.startsWith('-')) === 'apply') {
      ask = 'terraform apply costs money: only inside a window the owner approved (RunId, cap, teardown).';
    }
    const publishes = name === 'gh' && /^(pr|issue)$/.test(words[1] || '') && /^(create|edit|comment|review)$/.test(words[2] || '');
    if (publishes && FOOTER.test(text)) return { decision: 'deny', reason: 'No "Generated with" line in pull requests or comments (owner rule).' };
  }
  return ask ? { decision: 'ask', reason: ask } : null;
}

const normal = p => path.win32.normalize(p.replace(/^\/([a-zA-Z])\//, '$1:/')).replace(/\\/g, '/').toLowerCase();

function checkFile(file) {
  const hit = FROZEN.find(p => normal(file).includes('/' + p + '/') || normal(file).startsWith(p + '/'));
  return hit ? { decision: 'deny', reason: 'Frozen official data (tag dataset-v1): ' + hit + '. Report a wrong figure; do not edit it.' } : null;
}

function check(call) {
  const input = call.tool_input || {};
  if (typeof input.command === 'string') return checkCommand(input.command);
  const file = input.file_path || input.notebook_path;
  return typeof file === 'string' ? checkFile(file) : null;
}

module.exports = { check, commands };

if (require.main === module) {
  const result = check(JSON.parse(fs.readFileSync(0, 'utf8')));
  if (result) {
    process.stdout.write(JSON.stringify({ hookSpecificOutput: {
      hookEventName: 'PreToolUse', permissionDecision: result.decision, permissionDecisionReason: result.reason } }));
  }
}
