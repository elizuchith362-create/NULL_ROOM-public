const fs = require('node:fs');
const token = process.env.GITHUB_REPORT_TOKEN;
const repository = process.env.GITHUB_REPOSITORY || 'elizuchith362-create/NULL_ROOM';
const testedSha = process.env.CIRCLE_SHA1 || process.env.GITHUB_SHA;
const reportBranch = 'ci-test-reports';
const reportSuite = process.env.CI_TEST_SUITE || (process.env.CIRCLE_BRANCH === 'release/2d-latest' ? '2d' : '3d');
const api = 'https://api.github.com';
function readJson(file) { try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return null; } }
function collect(suite, failures, skipped, flaky, parent = '') {
  const title = [parent, suite.title].filter(Boolean).join(' › ');
  for (const spec of suite.specs || []) for (const test of spec.tests || []) {
    const testTitle = [title, spec.title].filter(Boolean).join(' › ');
    const results = test.results || [];
    for (const result of results) {
      const detail = { title: testTitle, status: result.status, retry: result.retry ?? 0,
        durationMs: result.duration ?? null,
        error: (result.errors || []).map(e => e.message || e.stack || '').filter(Boolean).join('\n').slice(0, 5000) };
      if (['failed', 'timedOut', 'interrupted'].includes(result.status)) failures.push(detail);
      if (result.status === 'skipped') skipped.push(detail);
    }
    if (results.some(r => ['failed', 'timedOut', 'interrupted'].includes(r.status)) && results.some(r => r.status === 'passed')) {
      flaky.push({ title: testTitle, attempts: results.map(r => ({ status: r.status, retry: r.retry ?? 0, durationMs: r.duration ?? null,
        error: (r.errors || []).map(e => e.message || e.stack || '').filter(Boolean).join('\n').slice(0, 3000) })) });
    }
  }
  for (const child of suite.suites || []) collect(child, failures, skipped, flaky, title);
}
async function request(method, endpoint, body) {
  const response = await fetch(api + endpoint, { method, headers: {
    Authorization: 'Bearer ' + token, Accept: 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28', 'Content-Type': 'application/json'
  }, body: body ? JSON.stringify(body) : undefined });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) { const e = new Error('GitHub API ' + method + ' ' + endpoint + ': ' + response.status + ' ' + (data.message || response.statusText)); e.status = response.status; throw e; }
  return data;
}
async function main() {
  // Report publication is optional. Missing a project-level token must never
  // turn an otherwise successful source-test job into a failed CI build.
  if (!token) {
    console.warn('GITHUB_REPORT_TOKEN is not configured; skipping optional GitHub report publication.');
    return;
  }
  const report = readJson('test-results/results.json');
  const failures = [], skipped = [], flaky = [];
  if (report) for (const suite of report.suites || []) collect(suite, failures, skipped, flaky);
  const reportAvailable = report !== null;
  const reportError = reportAvailable ? null : 'Playwright JSON report is missing or invalid; inspect the CircleCI steps before npm test completed.';
  const stats = report?.stats || {};
  // Playwright owns and clears its default test-results output directory at test
  // startup. Keep CI command logs in build/ci-logs, then read both paths for
  // compatibility with older jobs that may still have archived the legacy path.
  const ciLogDirectories = ['build/ci-logs', 'test-results/ci-logs'];
  const ciLogs = [];
  for (const directory of ciLogDirectories) {
    if (!fs.existsSync(directory)) continue;
    const files = fs.readdirSync(directory)
      .filter(name => name.endsWith('.log'))
      .sort();
    for (const file of files) {
      const fullPath = directory + '/' + file;
      const raw = fs.readFileSync(fullPath, 'utf8');
      const lines = raw.split(/\r?\n/);
      const tail = lines.slice(-180).join('\n').slice(-16000);
      ciLogs.push({ file: fullPath, tail, truncated: raw.length > tail.length });
    }
  }
  const timestamp = new Date().toISOString();
  const md = [
    '# NULL_ROOM CI 测试报告', '',
    '- 生成时间：' + timestamp,
    '- Commit：' + (testedSha || 'unknown'),
    '- Branch：' + (process.env.CIRCLE_BRANCH || 'unknown'),
    '- Suite：' + reportSuite,
    '- Pipeline：' + (process.env.CIRCLE_BUILD_URL || 'unknown'),
    '- Playwright JSON：' + (reportAvailable ? '已生成' : '缺失或无效'),
    '- Passed：' + (reportAvailable ? (stats.expected ?? '未知') : '未知'),
    '- Failed：' + (reportAvailable ? (stats.unexpected ?? failures.length) : '未知（报告缺失）'),
    '- Flaky：' + (stats.flaky ?? '未知'),
    '- Skipped：' + (stats.skipped ?? '未知'), '', '## CI 阶段日志', '',
    ...(ciLogs.length ? ciLogs.flatMap(log => ['### ' + log.file, '', '~~~~text', log.tail, '~~~~', '']) : ['没有找到归档的阶段日志。', '']),
    '## Flaky 测试明细', ''
  ];
  if (!flaky.length) md.push('未检测到“失败后重试通过”的测试明细。', '');
  for (const f of flaky) md.push('### ' + f.title, '', ...f.attempts.map(a => '- Retry ' + a.retry + '：' + a.status + (a.durationMs == null ? '' : '（' + a.durationMs + 'ms）') + (a.error ? '\\n  ' + a.error.replace(/\\n/g, '\\n  ') : '')), '');
  md.push('## 跳过测试明细', '');
  if (!skipped.length) md.push('未提取到跳过项明细。', '');
  for (const s of skipped) md.push('### ' + s.title, '', '状态：' + s.status, '重试序号：' + s.retry, s.error || '跳过原因未由 Playwright JSON reporter 提供', '');
  md.push('## 失败详情', '');
  if (!reportAvailable) md.push('Playwright JSON 报告未生成或无法解析，因此不能把失败数记为 0。请查看 CircleCI 中 npm test 之前及测试启动阶段的日志。', '');
  else if (!failures.length) md.push('未提取到失败项。');
  for (const f of failures) md.push('### ' + f.title, '', '状态：' + f.status, '', '\`\`\`text', f.error || '(无错误堆栈)', '\`\`\`', '');
  const json = JSON.stringify({ generatedAt: timestamp, repository, branch: process.env.CIRCLE_BRANCH || null,
    commit: testedSha || null, buildUrl: process.env.CIRCLE_BUILD_URL || null, suite: reportSuite, reportAvailable, reportError, stats, failures, skipped, flaky, ciLogs }, null, 2);
  try { await request('GET', '/repos/' + repository + '/git/ref/heads/' + reportBranch); }
  catch (e) {
    if (e.status !== 404 || !testedSha) throw e;
    await request('POST', '/repos/' + repository + '/git/refs', { ref: 'refs/heads/' + reportBranch, sha: testedSha });
  }
  async function put(file, content) {
    const endpoint = '/repos/' + repository + '/contents/' + file;
    const encoded = Buffer.from(content, 'utf8').toString('base64');
    const maxAttempts = 5;
    for (let attempt = 1; attempt <= maxAttempts; attempt++) {
      let sha;
      try {
        // Always read the latest blob SHA immediately before writing. Another
        // concurrent CI run may update this report between any two requests.
        sha = (await request('GET', endpoint + '?ref=' + reportBranch)).sha;
      } catch (e) {
        if (e.status !== 404) throw e;
      }
      try {
        await request('PUT', endpoint, {
          message: 'Update CI report for ' + (testedSha || 'unknown'),
          content: encoded,
          branch: reportBranch,
          ...(sha ? { sha } : {})
        });
        return;
      } catch (e) {
        // A 409 means the blob changed after our GET (or another run created
        // the file first). Re-fetch its SHA and retry a bounded number of times.
        if (e.status !== 409 || attempt === maxAttempts) throw e;
        const delayMs = 250 * (2 ** (attempt - 1));
        console.warn('Report update conflict for ' + file + '; retrying ' +
          (attempt + 1) + '/' + maxAttempts + ' after ' + delayMs + 'ms.');
        await new Promise(resolve => setTimeout(resolve, delayMs));
      }
    }
  }
  await put('reports/' + reportSuite + '/latest-ci-report.md', md.join('\n'));
  await put('reports/' + reportSuite + '/latest-ci-report.json', json);
  console.log('Published CI report to ' + repository + '/' + reportBranch + '/reports/');
}
main().catch(e => { console.error('Failed to publish CI report: ' + e.message); process.exitCode = 1; });
