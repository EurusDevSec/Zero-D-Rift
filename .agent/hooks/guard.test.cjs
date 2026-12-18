// Run: node .agent/hooks/guard.test.cjs
'use strict';
const assert = require('assert');
const path = require('path');
const { spawnSync } = require('child_process');
const { check } = require('./guard.cjs');

const decide = input => (check({ tool_input: input }) || {}).decision || 'none';
const cases = {
  deny: [
    'git add .', 'git add -A', 'cd x && git add --all', 'git -C ../repo add -Af', 'git add -f docs/thesis/a.docx', 'git status; git add .',
    'GIT_PAGER=cat git add .', 'git push --force origin x', 'git push -f', 'git push origin +x', 'git push --force-with-lease',
    'git push origin main', 'git push origin HEAD:main', 'git push -u origin HEAD:refs/heads/main',
    'git reset --hard HEAD~1', 'git clean -fd', 'git checkout -- .', 'git restore .',
    'gh pr create --body "Generated with [Claude Code](https://x)"', "gh pr create --body-file - <<'B'\nx\nGenerated with Claude Code\nB",
  ],
  ask: ['terraform apply plan.out', 'cd infra/terraform && terraform -chdir=. apply'],
  none: [
    'git add AGENTS.md CLAUDE.md', 'git add ./docs/a.md', 'git status --short', 'git push -u origin claude/agent-layer', 'git push origin docs/main-notes',
    'git reset HEAD a.md', 'git checkout -- a.md', 'git commit -m "explain why git add . is blocked"', 'echo "git push origin main"',
    'git commit -m "x\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"', "cat > a.md <<'E'\ngit add .\nE", 'rg "git reset --hard" docs',
    'terraform destroy -auto-approve', 'terraform plan -out plan.out', 'bash infra/p8-window/down.sh', 'bash experiments/run_trial.sh h1 001',
    'gh pr view 1 --json body | grep -c "generated with claude"', 'git merge --ff-only origin/main', 'git fetch origin main',
  ],
};
let n = 0;
for (const [want, list] of Object.entries(cases)) for (const c of list) { assert.strictEqual(decide({ command: c }), want, c); n++; }
for (const [f, want] of [
  ['R:\\p\\experiments\\runs\\campaign-v1\\x\\manifest.json', 'deny'], ['/r/p/experiments/analysis/campaign-v1/coded/pairs.csv', 'deny'],
  ['experiments/runs/campaign-v1/a.json', 'deny'], ['R:/p/experiments/runs/campaign-v10/a.json', 'none'], ['R:/p/experiments/analysis/report_claims.py', 'none'],
]) { assert.strictEqual(decide({ file_path: f }), want, f); n++; }

const run = input => spawnSync(process.execPath, [path.join(__dirname, 'guard.cjs')], { input, encoding: 'utf8' });
const blocked = run(JSON.stringify({ tool_name: 'Bash', tool_input: { command: 'git add .' } }));
assert.strictEqual(JSON.parse(blocked.stdout).hookSpecificOutput.permissionDecision, 'deny');
const quiet = run(JSON.stringify({ tool_name: 'Bash', tool_input: { command: 'ls' } }));
assert.deepStrictEqual([quiet.status, quiet.stdout], [0, '']);
n += 2;
console.log('GUARD_TEST=PASS cases=' + n);
