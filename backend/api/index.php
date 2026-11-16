<?php
declare(strict_types=1);

/**
 * API Teman Kelompok (PHP + MySQL).
 * Semua data mahasiswa berasal dari akun yang mendaftar lewat /api/register.
 * Dokumentasi endpoint: lihat ../README.md
 */

header('Content-Type: application/json; charset=utf-8');
// CORS hanya dibutuhkan kalau API dipanggil dari browser. Isi env CORS_ORIGIN (mis. https://situsmu.ac.id)
// untuk mengizinkan satu asal tertentu; kosong = tidak ada header CORS (bawaan, paling aman).
$corsOrigin = getenv('CORS_ORIGIN');
if ($corsOrigin !== false && $corsOrigin !== '') {
    header('Access-Control-Allow-Origin: ' . $corsOrigin);
    header('Access-Control-Allow-Headers: Authorization, Content-Type');
    header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
}
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

// ------------------------------------------------------------------ util
function env(string $k, string $d): string
{
    $v = getenv($k);
    return ($v === false || $v === '') ? $d : $v;
}

function out(mixed $data, int $code = 200): never
{
    http_response_code($code);
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function fail(string $msg, int $code = 400): never
{
    out(['error' => $msg], $code);
}

set_exception_handler(function (Throwable $e): void {
    http_response_code(500);
    $err = ['error' => 'Terjadi kesalahan server.'];
    if (env('APP_DEBUG', '') === '1') {
        $err['detail'] = $e->getMessage();
    }
    echo json_encode($err);
});

function db(): PDO
{
    static $pdo = null;
    if ($pdo !== null) {
        return $pdo;
    }
    if (env('DB_DRIVER', 'mysql') === 'sqlite') { // dipakai untuk pengujian lokal
        $pdo = new PDO('sqlite:' . env('DB_FILE', '/tmp/tk.sqlite'));
        $pdo->exec('PRAGMA foreign_keys = ON');
    } else {
        $dsn = 'mysql:host=' . env('DB_HOST', 'mysql') . ';dbname=' . env('DB_NAME', 'temankelompok') . ';charset=utf8mb4';
        $pdo = new PDO($dsn, env('DB_USER', 'app'), env('DB_PASS', 'app'));
    }
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $pdo->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE, PDO::FETCH_ASSOC);
    ensure_schema($pdo);
    return $pdo;
}

/** Kode unik per mata kuliah, contoh MK-7QX2. */
function gen_course_code(PDO $pdo): string
{
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    $st = $pdo->prepare('SELECT 1 AS x FROM courses WHERE code = ?');
    do {
        $code = 'MK-';
        for ($i = 0; $i < 4; $i++) {
            $code .= $chars[random_int(0, strlen($chars) - 1)];
        }
        $st->execute([$code]);
        $taken = $st->fetch() !== false;
    } while ($taken);
    return $code;
}

function col_exists(PDO $pdo, string $table, string $col): bool
{
    try {
        $pdo->query("SELECT $col FROM $table LIMIT 1");
        return true;
    } catch (Throwable $e) {
        return false;
    }
}

/**
 * Database lama dimigrasi otomatis: kolom/tabel baru ditambahkan bila belum ada
 * (kode per mata kuliah, masa berlaku token, kunci hasil, kehadiran, nama & ketua kelompok).
 */
function ensure_schema(PDO $pdo): void
{
    $engine = env('DB_DRIVER', 'mysql') === 'sqlite' ? '' : ' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4';

    if (!col_exists($pdo, 'courses', 'code')) {
        $pdo->exec('ALTER TABLE courses ADD COLUMN code VARCHAR(20) NULL');
        try {
            $pdo->exec('CREATE UNIQUE INDEX uq_courses_code ON courses (code)');
        } catch (Throwable $e) {
            // indeks sudah ada
        }
    }
    $missing = $pdo->query("SELECT id FROM courses WHERE code IS NULL OR code = ''")->fetchAll(PDO::FETCH_COLUMN);
    if ($missing) {
        $up = $pdo->prepare('UPDATE courses SET code = ? WHERE id = ?');
        foreach ($missing as $id) {
            $up->execute([gen_course_code($pdo), $id]);
        }
    }

    if (!col_exists($pdo, 'tasks', 'draw_id')) {
        $pdo->exec('ALTER TABLE tasks ADD COLUMN draw_id INT NULL');
        // tugas lama memakai pembagian terbaru matkulnya (itu yang dipakai sebelum ada pilihan pembagian)
        $pdo->exec('UPDATE tasks SET draw_id = (SELECT MAX(d.id) FROM draws d WHERE d.course_id = tasks.course_id)');
    }

    foreach ([
        ['users', 'token_expires', 'BIGINT NULL'],
        ['users', 'failed_logins', 'INT NOT NULL DEFAULT 0'],
        ['users', 'lock_until', 'BIGINT NULL'],
        ['users', 'reset_requested_at', 'BIGINT NULL'],
        ['users', 'avatar', 'MEDIUMTEXT NULL'],
        ['users', 'avatar_v', 'BIGINT NULL'],
        ['users', 'recovery_hash', 'VARCHAR(255) NULL'],
        ['draws', 'locked', 'TINYINT NOT NULL DEFAULT 0'],
    ] as [$t, $c, $def]) {
        if (!col_exists($pdo, $t, $c)) {
            $pdo->exec("ALTER TABLE $t ADD COLUMN $c $def");
        }
    }

    $pdo->exec("CREATE TABLE IF NOT EXISTS attendance (
        course_id INT NOT NULL,
        user_id INT NOT NULL,
        day VARCHAR(10) NOT NULL,
        status VARCHAR(10) NOT NULL,
        PRIMARY KEY (course_id, user_id, day),
        FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    )$engine");
    // satu akun boleh masuk di beberapa perangkat sekaligus; token disimpan sebagai hash SHA-256
    $pdo->exec("CREATE TABLE IF NOT EXISTS sessions (
        token_hash CHAR(64) NOT NULL PRIMARY KEY,
        user_id INT NOT NULL,
        device VARCHAR(80) NULL,
        created_at BIGINT NOT NULL,
        expires_at BIGINT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    )$engine");
    $pdo->exec("CREATE TABLE IF NOT EXISTS login_attempts (
        k VARCHAR(64) NOT NULL PRIMARY KEY,
        fails INT NOT NULL DEFAULT 0,
        lock_until BIGINT NULL,
        updated_at BIGINT NOT NULL
    )$engine");
    $pdo->exec("CREATE TABLE IF NOT EXISTS group_meta (
        draw_id INT NOT NULL,
        idx INT NOT NULL,
        title VARCHAR(60) NULL,
        leader_nim VARCHAR(30) NULL,
        PRIMARY KEY (draw_id, idx),
        FOREIGN KEY (draw_id) REFERENCES draws(id) ON DELETE CASCADE
    )$engine");
}

function q(string $sql, array $p = []): PDOStatement
{
    $st = db()->prepare($sql);
    $st->execute($p);
    return $st;
}

function all(string $sql, array $p = []): array
{
    return q($sql, $p)->fetchAll();
}

function one(string $sql, array $p = []): ?array
{
    $r = q($sql, $p)->fetch();
    return $r === false ? null : $r;
}

function insert(string $sql, array $p = []): int
{
    q($sql, $p);
    return (int) db()->lastInsertId();
}

function body(): array
{
    $raw = file_get_contents('php://input');
    $j = json_decode($raw === false ? '' : $raw, true);
    return is_array($j) ? $j : [];
}

function str(array $b, string $k): string
{
    return trim((string) ($b[$k] ?? ''));
}

function now_ms(): int
{
    return (int) round(microtime(true) * 1000);
}

function auth(): array
{
    $h = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if ($h === '' && function_exists('getallheaders')) {
        foreach (getallheaders() as $k => $v) {
            if (strtolower($k) === 'authorization') {
                $h = $v;
            }
        }
    }
    if (!preg_match('/^Bearer\s+([a-f0-9]{64})$/i', $h, $m)) {
        fail('Silakan masuk dulu.', 401);
    }
    $GLOBALS['tk_token'] = strtolower($m[1]);
    $hash = hash('sha256', $GLOBALS['tk_token']);
    $now = now_ms();
    $sess = one('SELECT user_id, expires_at FROM sessions WHERE token_hash = ?', [$hash]);
    if ($sess) {
        if ((int) $sess['expires_at'] < $now) {
            q('DELETE FROM sessions WHERE token_hash = ?', [$hash]);
            fail('Sesi berakhir, silakan masuk lagi.', 401);
        }
        $u = one('SELECT * FROM users WHERE id = ?', [$sess['user_id']]);
        if ($u) {
            return $u;
        }
    }
    // token lama (sebelum ada tabel sessions) tetap berlaku sampai kedaluwarsa
    $u = one('SELECT * FROM users WHERE token = ?', [$GLOBALS['tk_token']]);
    if (!$u || (($u['token_expires'] ?? null) !== null && (int) $u['token_expires'] < $now)) {
        fail('Sesi berakhir, silakan masuk lagi.', 401);
    }
    return $u;
}

function need_role(array $u, string $role): void
{
    if ($u['role'] !== $role) {
        fail($role === 'dosen' ? 'Hanya dosen yang bisa melakukan ini.' : 'Hanya mahasiswa yang bisa melakukan ini.', 403);
    }
}

/** Alamat foto profil (relatif terhadap API); ?v= dipakai agar cache ikut berganti saat foto diubah. */
function avatar_path(mixed $id, mixed $v): ?string
{
    return $v ? '/avatar/' . $id . '?v=' . $v : null;
}

function user_json(array $u): array
{
    return [
        'avatar' => avatar_path($u['id'], $u['avatar_v'] ?? null),
        'id' => (string) $u['id'],
        'name' => $u['name'],
        'email' => $u['email'],
        'role' => $u['role'],
        'nim' => $u['nim'] ?? '',
        'code' => $u['lecturer_code'] ?? '',
        'has_recovery' => !empty($u['recovery_hash']),
    ];
}

function iso(string $dt): string
{
    return str_replace(' ', 'T', $dt);
}

function parse_dt(string $s): string
{
    $d = date_create($s);
    if (!$d) {
        fail('Format tanggal tidak valid.');
    }
    return $d->format('Y-m-d H:i:s');
}

function short_dt(string $dt): string
{
    $m = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    $t = strtotime($dt);
    return date('j', $t) . ' ' . $m[(int) date('n', $t) - 1] . ', ' . date('H.i', $t);
}

function notify(int $uid, string $tone, string $tag, string $title, string $sub): void
{
    q(
        'INSERT INTO notifications (user_id, tone, tag, title, subtitle, created_at, is_read) VALUES (?,?,?,?,?,?,0)',
        [$uid, $tone, $tag, $title, $sub, now_ms()]
    );
}

function students_of(int $courseId): array
{
    return all(
        'SELECT u.id, u.name, u.nim, u.reset_requested_at, u.avatar_v FROM enrollments e JOIN users u ON u.id = e.user_id
         WHERE e.course_id = ? AND u.role = ? ORDER BY u.name',
        [$courseId, 'mahasiswa']
    );
}

function notify_students(int $courseId, string $tone, string $tag, string $title, string $sub): void
{
    foreach (students_of($courseId) as $s) {
        notify((int) $s['id'], $tone, $tag, $title, $sub);
    }
}

function own_course(array $u, mixed $id): array
{
    $c = one('SELECT * FROM courses WHERE id = ? AND owner_id = ?', [(int) $id, $u['id']]);
    if (!$c) {
        fail('Mata kuliah tidak ditemukan.', 404);
    }
    return $c;
}

/** Anggota tiap kelompok dari pembagian terbaru sebuah mata kuliah: [idx => [users]] */
function latest_members(int $courseId): array
{
    $d = one('SELECT * FROM draws WHERE course_id = ? ORDER BY id DESC LIMIT 1', [$courseId]);
    if (!$d) {
        return [];
    }
    return draw_members_map($d);
}

function draw_members_map(array $d): array
{
    if ((int) $d['gacha'] === 1) {
        $rows = all(
            'SELECT dm.idx, u.id, u.name, u.nim, u.avatar_v FROM draw_members dm JOIN users u ON u.id = dm.user_id
             WHERE dm.draw_id = ? ORDER BY dm.idx, u.id',
            [$d['id']]
        );
    } else {
        $rows = all(
            'SELECT sm.idx, u.id, u.name, u.nim, u.avatar_v FROM session_members sm JOIN users u ON u.id = sm.user_id
             WHERE sm.session_id = ? ORDER BY sm.idx, sm.joined_at, u.id',
            [$d['session_id']]
        );
    }
    $map = [];
    foreach ($rows as $r) {
        $map[(int) $r['idx']][] = $r;
    }
    return $map;
}

/** Kelompok awal untuk tugas baru, mengikuti pembagian terbaru. */
/**
 * Kelompok awal sebuah tugas. Dengan $d (pembagian tertentu) kelompoknya mengikuti pembagian itu;
 * tanpa pembagian, tugas dianggap untuk seluruh kelas (satu "kelompok").
 */
function initial_groups(int $courseId, ?array $d = null): array
{
    if (!$d) {
        return [['Seluruh kelas', max(count(students_of($courseId)), 1)]];
    }
    $map = draw_members_map($d);
    $n = max((int) $d['group_count'], 1);
    $cap = 0;
    if ($d['session_id']) {
        $s = one('SELECT capacity FROM join_sessions WHERE id = ?', [$d['session_id']]);
        $cap = (int) ($s['capacity'] ?? 0);
    }
    $out = [];
    for ($i = 0; $i < $n; $i++) {
        $c = count($map[$i] ?? []);
        $out[] = ['Kelompok ' . ($i + 1), $c > 0 ? $c : max($cap, 1)];
    }
    return $out;
}

function seed_task_groups(int $taskId, int $courseId, ?array $d): void
{
    q('DELETE FROM task_groups WHERE task_id = ?', [$taskId]);
    foreach (initial_groups($courseId, $d) as $i => [$gname, $size]) {
        q('INSERT INTO task_groups (task_id, idx, name, size, accepted) VALUES (?,?,?,?,0)', [$taskId, $i, $gname, $size]);
    }
}

/** Anggota tiap kelompok untuk sebuah tugas: dari pembagian yang dipilih tugas itu. */
function task_members(array $t): array
{
    if ($t['draw_id'] ?? null) {
        $d = one('SELECT * FROM draws WHERE id = ?', [$t['draw_id']]);
        if ($d) return draw_members_map($d);
    }
    return [0 => students_of((int) $t['course_id'])];
}

// ------------------------------------------------------------------ serializer
function task_json(array $t): array
{
    $gs = all('SELECT * FROM task_groups WHERE task_id = ? ORDER BY idx', [$t['id']]);
    return [
        'id' => (string) $t['id'],
        'course_id' => (string) $t['course_id'],
        'draw_id' => ($t['draw_id'] ?? null) ? (string) $t['draw_id'] : null,
        'title' => $t['title'],
        'deadline' => iso((string) $t['deadline']),
        'note' => (string) ($t['note'] ?? ''),
        'groups' => array_map(fn($g) => [
            'name' => $g['name'],
            'size' => (int) $g['size'],
            'accepted' => (int) $g['accepted'] === 1,
            'accepted_at' => $g['accepted_at'] === null ? null : (int) $g['accepted_at'],
        ], $gs),
    ];
}

function members_json(array $rows): array
{
    return array_map(fn($r) => [
        'name' => $r['name'],
        'nim' => $r['nim'],
        'avatar' => isset($r['id']) ? avatar_path($r['id'], $r['avatar_v'] ?? null) : null,
    ], $rows);
}

function session_json(array $s, array $u): array
{
    $isDosen = $u['role'] === 'dosen';
    $verified = $isDosen || one('SELECT 1 AS x FROM session_verified WHERE session_id = ? AND user_id = ?', [$s['id'], $u['id']]) !== null;
    $counts = [];
    foreach (all('SELECT idx, COUNT(*) AS c FROM session_members WHERE session_id = ? GROUP BY idx', [$s['id']]) as $r) {
        $counts[(int) $r['idx']] = (int) $r['c'];
    }
    $groups = [];
    if ($verified) {
        for ($i = 0; $i < (int) $s['group_count']; $i++) {
            $groups[] = ['name' => 'Kelompok ' . ($i + 1), 'capacity' => (int) $s['capacity'], 'count' => $counts[$i] ?? 0];
        }
    }
    $mine = one('SELECT idx FROM session_members WHERE session_id = ? AND user_id = ?', [$s['id'], $u['id']]);
    return [
        'id' => (string) $s['id'],
        'course_id' => (string) $s['course_id'],
        'pin' => $isDosen ? $s['pin'] : '',
        'ends_at' => (int) $s['ends_at'],
        'pin_verified' => $verified,
        'groups' => $groups,
        'my_group' => $mine ? (int) $mine['idx'] : null,
    ];
}

function build_sync(array $u): array
{
    $isDosen = $u['role'] === 'dosen';
    $courses = $isDosen
        ? all('SELECT c.*, o.name AS lecturer FROM courses c JOIN users o ON o.id = c.owner_id WHERE c.owner_id = ? ORDER BY c.id', [$u['id']])
        : all('SELECT c.*, o.name AS lecturer FROM enrollments e JOIN courses c ON c.id = e.course_id JOIN users o ON o.id = c.owner_id WHERE e.user_id = ? ORDER BY e.created_at, c.id', [$u['id']]);
    $ids = array_map(fn($c) => (int) $c['id'], $courses);
    $in = $ids ? implode(',', $ids) : '0';

    $coursesJson = [];
    foreach ($courses as $c) {
        $latest = one('SELECT group_count FROM draws WHERE course_id = ? ORDER BY id DESC LIMIT 1', [$c['id']]);
        $coursesJson[] = [
            'id' => (string) $c['id'],
            'name' => $c['name'],
            'lecturer' => $c['lecturer'],
            'code' => (string) $c['code'],
            'group_count' => (int) ($latest['group_count'] ?? 0),
            'students' => array_map(fn($r) => [
                'name' => $r['name'],
                'nim' => $r['nim'],
                'avatar' => avatar_path($r['id'], $r['avatar_v'] ?? null),
                // mahasiswa minta reset kata sandi dalam 24 jam terakhir
                'reset_requested' => $r['reset_requested_at'] !== null
                    && now_ms() - (int) $r['reset_requested_at'] < 86400000,
            ], students_of((int) $c['id'])),
        ];
    }

    $tasks = array_map('task_json', all("SELECT * FROM tasks WHERE course_id IN ($in) ORDER BY deadline"));

    $history = [];
    foreach (($isDosen ? all("SELECT d.*, c.name AS cname FROM draws d JOIN courses c ON c.id = d.course_id WHERE d.course_id IN ($in) ORDER BY d.id DESC") : []) as $d) {
        $roster = [];
        foreach (draw_members_map($d) as $idx => $ms) {
            $roster[] = ['name' => 'Kelompok ' . ($idx + 1), 'members' => members_json($ms)];
        }
        // hanya hasil gacha yang boleh ditukar anggotanya; sesi join cukup dilihat (roster)
        $groups = (int) $d['gacha'] === 1 ? $roster : null;
        $meta = [];
        if ((int) $d['gacha'] === 1) {
            foreach (all('SELECT * FROM group_meta WHERE draw_id = ?', [$d['id']]) as $m) {
                $meta[] = ['idx' => (int) $m['idx'], 'title' => $m['title'], 'leader_nim' => $m['leader_nim']];
            }
        }
        $history[] = [
            'locked' => (int) ($d['locked'] ?? 0) === 1,
            'roster' => $roster,
            'meta' => $meta,
            'id' => (string) $d['id'],
            'course_id' => (string) $d['course_id'],
            'course_name' => $d['cname'],
            'date' => (int) $d['created_at'],
            'gacha' => (int) $d['gacha'] === 1,
            'group_count' => (int) $d['group_count'],
            'student_count' => (int) $d['student_count'],
            'groups' => $groups,
        ];
    }

    $myGroups = [];
    if (!$isDosen) {
        foreach (all('SELECT d.* FROM draw_members dm JOIN draws d ON d.id = dm.draw_id WHERE dm.user_id = ? AND d.gacha = 1', [$u['id']]) as $d) {
            $mine = one('SELECT idx FROM draw_members WHERE draw_id = ? AND user_id = ?', [$d['id'], $u['id']]);
            $map = draw_members_map($d);
            $ms = $map[(int) $mine['idx']] ?? [];
            $gm = one('SELECT title, leader_nim FROM group_meta WHERE draw_id = ? AND idx = ?', [$d['id'], (int) $mine['idx']]);
            $myGroups[] = [
                'course_id' => (string) $d['course_id'],
                'group_name' => 'Kelompok ' . ((int) $mine['idx'] + 1),
                'member_count' => count($ms),
                'date' => (int) $d['created_at'],
                'gacha' => true,
                'draw_id' => (string) $d['id'],
                'title' => $gm['title'] ?? null,
                'leader_nim' => $gm['leader_nim'] ?? null,
                'from_session' => false,
                'members' => members_json($ms),
            ];
        }
        foreach (all('SELECT sm.*, s.course_id FROM session_members sm JOIN join_sessions s ON s.id = sm.session_id WHERE sm.user_id = ?', [$u['id']]) as $r) {
            $ms = all(
                'SELECT u.id, u.name, u.nim, u.avatar_v FROM session_members sm JOIN users u ON u.id = sm.user_id
                 WHERE sm.session_id = ? AND sm.idx = ? ORDER BY sm.joined_at, u.id',
                [$r['session_id'], $r['idx']]
            );
            $sd = one('SELECT id FROM draws WHERE session_id = ?', [$r['session_id']]);
            $myGroups[] = [
                'draw_id' => $sd ? (string) $sd['id'] : null,
                'course_id' => (string) $r['course_id'],
                'group_name' => 'Kelompok ' . ((int) $r['idx'] + 1),
                'member_count' => count($ms),
                'date' => (int) $r['joined_at'],
                'gacha' => false,
                'from_session' => true,
                'members' => members_json($ms),
            ];
        }
    }

    $s = one("SELECT * FROM join_sessions WHERE course_id IN ($in) ORDER BY id DESC LIMIT 1");

    $links = [];
    foreach (all("SELECT * FROM group_links WHERE course_id IN ($in)") as $l) {
        $links[$l['course_id'] . '|' . $l['group_name']] = $l['link'];
    }

    $notifs = array_map(fn($n) => [
        'tone' => $n['tone'],
        'tag' => $n['tag'],
        'title' => $n['title'],
        'subtitle' => $n['subtitle'],
        'created_at' => (int) $n['created_at'],
    ], all('SELECT * FROM notifications WHERE user_id = ? ORDER BY id DESC LIMIT 60', [$u['id']]));
    $unread = one('SELECT COUNT(*) AS c FROM notifications WHERE user_id = ? AND is_read = 0', [$u['id']]);

    $att = [];
    if ($isDosen) {
        $since = date('Y-m-d', strtotime('-180 days'));
        foreach (all(
            "SELECT a.course_id, a.day, a.status, u.nim FROM attendance a JOIN users u ON u.id = a.user_id
             WHERE a.course_id IN ($in) AND a.day >= ? ORDER BY a.day DESC",
            [$since]
        ) as $r) {
            $att[] = ['course_id' => (string) $r['course_id'], 'day' => $r['day'], 'nim' => $r['nim'], 'status' => $r['status']];
        }
    }

    return [
        'user' => user_json($u),
        'attendance' => $att,
        'courses' => $coursesJson,
        'tasks' => $tasks,
        'gacha_history' => $history,
        'my_groups' => $myGroups,
        'session' => $s ? session_json($s, $u) : null,
        'group_links' => (object) $links,
        'notifications' => $notifs,
        'unread' => (int) ($unread['c'] ?? 0) > 0,
        'server_time' => now_ms(),
    ];
}

// ------------------------------------------------------------------ handlers
/** Membuat sesi baru (token berlaku 30 hari). Satu akun boleh punya beberapa sesi; paling banyak 8 yang terbaru. */
function new_token(int $uid): string
{
    $t = bin2hex(random_bytes(32));
    $now = now_ms();
    $device = mb_substr((string) ($_SERVER['HTTP_USER_AGENT'] ?? ''), 0, 80);
    q('INSERT INTO sessions (token_hash, user_id, device, created_at, expires_at) VALUES (?,?,?,?,?)',
        [hash('sha256', $t), $uid, $device, $now, $now + 30 * 86400 * 1000]);
    q('DELETE FROM sessions WHERE expires_at < ?', [$now]);
    $keep = array_column(all('SELECT token_hash FROM sessions WHERE user_id = ? ORDER BY created_at DESC, token_hash', [$uid]), 'token_hash');
    foreach (array_slice($keep, 8) as $old) {
        q('DELETE FROM sessions WHERE token_hash = ?', [$old]);
    }
    return $t;
}

/** Mengeluarkan akun dari semua perangkat (setelah ganti/reset password). */
function revoke_sessions(int $uid): void
{
    q('DELETE FROM sessions WHERE user_id = ?', [$uid]);
    q('UPDATE users SET token = NULL, token_expires = NULL WHERE id = ?', [$uid]);
}

// ------------------------------------------------------------------ pembatas percobaan (rate limit)
function client_ip(): string
{
    // di belakang proxy (Caddy) alamat asli ada di X-Forwarded-For; aktifkan hanya bila TRUST_PROXY=1
    if (env('TRUST_PROXY', '') === '1' && !empty($_SERVER['HTTP_X_FORWARDED_FOR'])) {
        $parts = array_map('trim', explode(',', (string) $_SERVER['HTTP_X_FORWARDED_FOR']));
        $last = end($parts);
        if ($last !== false && filter_var($last, FILTER_VALIDATE_IP)) {
            return $last;
        }
    }
    return (string) ($_SERVER['REMOTE_ADDR'] ?? '0.0.0.0');
}

/** Kunci pembatas: gabungan email + IP (agar orang lain tidak bisa mengunci akunmu dari IP lain) dan IP saja. */
function throttle_keys(string $scope, string $email): array
{
    $ip = client_ip();
    return [
        ['k' => substr(hash('sha256', $scope . '|' . $email . '|' . $ip), 0, 60), 'max' => 5],
        ['k' => substr(hash('sha256', 'ip|' . $ip), 0, 60), 'max' => 30],
    ];
}

function throttle_check(array $keys): void
{
    $now = now_ms();
    foreach ($keys as $key) {
        $r = one('SELECT lock_until FROM login_attempts WHERE k = ?', [$key['k']]);
        if ($r && (int) ($r['lock_until'] ?? 0) > $now) {
            fail('Terlalu banyak percobaan. Coba lagi dalam ' . (int) ceil(((int) $r['lock_until'] - $now) / 60000) . ' menit.', 429);
        }
    }
}

/** Mencatat satu kegagalan. Mengembalikan sisa percobaan untuk kunci pertama (email+IP), 0 bila baru terkunci. */
function throttle_fail(array $keys): int
{
    $now = now_ms();
    $left = 0;
    foreach ($keys as $i => $key) {
        $r = one('SELECT fails, lock_until, updated_at FROM login_attempts WHERE k = ?', [$key['k']]);
        $fails = $r ? (int) $r['fails'] : 0;
        if ($r && $now - (int) $r['updated_at'] > 15 * 60000) {
            $fails = 0; // jendela 15 menit
        }
        $fails++;
        $lock = null;
        if ($fails >= $key['max']) {
            $lock = $now + 5 * 60000;
            $fails = 0;
        }
        if ($r) {
            q('UPDATE login_attempts SET fails = ?, lock_until = ?, updated_at = ? WHERE k = ?', [$fails, $lock, $now, $key['k']]);
        } else {
            q('INSERT INTO login_attempts (k, fails, lock_until, updated_at) VALUES (?,?,?,?)', [$key['k'], $fails, $lock, $now]);
        }
        if ($i === 0) {
            $left = $lock ? 0 : $key['max'] - $fails;
        }
    }
    return $left;
}

function throttle_clear(array $keys): void
{
    // hanya kunci email+IP yang dihapus; pembatas IP tetap berjalan
    q('DELETE FROM login_attempts WHERE k = ?', [$keys[0]['k']]);
}

/** Kode pemulihan dosen, mis. K7QM-3XWD-9RPA (12 karakter, tanpa huruf/angka yang mirip). */
function gen_recovery_code(): string
{
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    $c = '';
    for ($i = 0; $i < 12; $i++) {
        $c .= $chars[random_int(0, strlen($chars) - 1)];
        if ($i % 4 === 3 && $i < 11) {
            $c .= '-';
        }
    }
    return $c;
}

function norm_recovery(string $c): string
{
    return strtoupper((string) preg_replace('/[^A-Za-z0-9]/', '', $c));
}

function set_recovery_code(int $uid): string
{
    $code = gen_recovery_code();
    q('UPDATE users SET recovery_hash = ? WHERE id = ?', [password_hash(norm_recovery($code), PASSWORD_DEFAULT), $uid]);
    return $code;
}

function h_register(): never
{
    $b = body();
    $name = str($b, 'name');
    $email = strtolower(str($b, 'email'));
    $pass = (string) ($b['password'] ?? '');
    $role = str($b, 'role');
    $nim = str($b, 'nim');
    if ($name === '') fail('Nama lengkap wajib diisi.');
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) fail('Email tidak valid.');
    if (strlen($pass) < 6) fail('Password minimal 6 karakter.');
    if (!in_array($role, ['dosen', 'mahasiswa'], true)) fail('Pilih jenis akun.');
    if ($role === 'mahasiswa') {
        if ($nim === '') fail('NIM wajib diisi untuk mahasiswa.');
        if (one('SELECT 1 AS x FROM users WHERE nim = ? AND role = ?', [$nim, 'mahasiswa'])) fail('NIM sudah terdaftar.', 409);
    } else {
        $nim = '';
    }
    if (one('SELECT 1 AS x FROM users WHERE email = ?', [$email])) fail('Email sudah terdaftar. Silakan masuk.', 409);

    $code = null;
    if ($role === 'dosen') {
        $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
        do {
            $code = 'DSN-';
            for ($i = 0; $i < 4; $i++) {
                $code .= $chars[random_int(0, strlen($chars) - 1)];
            }
        } while (one('SELECT 1 AS x FROM users WHERE lecturer_code = ?', [$code]));
    }
    $id = insert(
        'INSERT INTO users (role, name, email, nim, password_hash, lecturer_code, created_at) VALUES (?,?,?,?,?,?,?)',
        [$role, $name, $email, $nim, password_hash($pass, PASSWORD_DEFAULT), $code, now_ms()]
    );
    notify($id, 'green', 'Info', 'Selamat datang di Teman Kelompok', 'Akunmu sudah siap dipakai.');
    $res = [];
    if ($role === 'dosen') {
        $res['recovery_code'] = set_recovery_code($id); // ditampilkan sekali; hanya hash-nya yang disimpan
    }
    $u = one('SELECT * FROM users WHERE id = ?', [$id]);
    out(['token' => new_token($id), 'user' => user_json($u)] + $res, 201);
}

function h_login(): never
{
    $b = body();
    $email = strtolower(str($b, 'email'));
    $keys = throttle_keys('login', $email);
    throttle_check($keys);
    $u = $email === '' ? null : one('SELECT * FROM users WHERE email = ?', [$email]);
    if (!$u) {
        throttle_fail($keys);
        fail('Akun tidak ditemukan. Silakan daftar dulu.', 404);
    }
    if (!password_verify((string) ($b['password'] ?? ''), $u['password_hash'])) {
        $left = throttle_fail($keys);
        if ($left <= 0) {
            fail('Password salah 5 kali. Coba lagi dalam 5 menit.', 429);
        }
        fail('Password salah. Sisa percobaan: ' . $left . '.', 401);
    }
    throttle_clear($keys);
    q('UPDATE users SET reset_requested_at = NULL WHERE id = ?', [$u['id']]);
    out(['token' => new_token((int) $u['id']), 'user' => user_json($u)]);
}

function h_logout(array $u): never
{
    $tok = (string) ($GLOBALS['tk_token'] ?? '');
    if ($tok !== '') {
        q('DELETE FROM sessions WHERE token_hash = ?', [hash('sha256', $tok)]);
        q('UPDATE users SET token = NULL, token_expires = NULL WHERE id = ? AND token = ?', [$u['id'], $tok]);
    }
    out(['ok' => true]);
}

/** Dosen lupa password: masuk lagi memakai kode pemulihan yang diberikan saat daftar. */
function h_recover(): never
{
    $b = body();
    $email = strtolower(str($b, 'email'));
    $new = (string) ($b['new_password'] ?? '');
    $keys = throttle_keys('recover', $email);
    throttle_check($keys);
    if (strlen($new) < 6) fail('Password baru minimal 6 karakter.');
    $u = $email === '' ? null : one('SELECT * FROM users WHERE email = ?', [$email]);
    $ok = $u && $u['role'] === 'dosen' && !empty($u['recovery_hash'])
        && password_verify(norm_recovery((string) ($b['code'] ?? '')), $u['recovery_hash']);
    if (!$ok) {
        $left = throttle_fail($keys);
        if ($left <= 0) {
            fail('Terlalu banyak percobaan. Coba lagi dalam 5 menit.', 429);
        }
        fail('Email atau kode pemulihan salah. Sisa percobaan: ' . $left . '.', 401);
    }
    throttle_clear($keys);
    throttle_clear(throttle_keys('login', $email));
    q('UPDATE users SET password_hash = ?, failed_logins = 0, lock_until = NULL WHERE id = ?', [password_hash($new, PASSWORD_DEFAULT), $u['id']]);
    revoke_sessions((int) $u['id']);
    $code = set_recovery_code((int) $u['id']); // kode lama sekali pakai
    notify((int) $u['id'], 'yellow', 'Info', 'Password direset', 'Password diganti lewat kode pemulihan. Simpan kode pemulihan yang baru.');
    $u = one('SELECT * FROM users WHERE id = ?', [$u['id']]);
    out(['token' => new_token((int) $u['id']), 'user' => user_json($u), 'recovery_code' => $code]);
}

/** Buat kode pemulihan baru (mis. akun dosen lama yang belum punya). Wajib konfirmasi password. */
function h_recovery_regen(array $u): never
{
    need_role($u, 'dosen');
    $keys = [['k' => substr(hash('sha256', 'regen|' . $u['id']), 0, 60), 'max' => 5]];
    throttle_check($keys);
    if (!password_verify((string) (body()['password'] ?? ''), $u['password_hash'])) {
        $left = throttle_fail($keys);
        fail($left <= 0 ? 'Terlalu banyak percobaan. Coba lagi dalam 5 menit.' : 'Password salah. Sisa percobaan: ' . $left . '.', $left <= 0 ? 429 : 403);
    }
    throttle_clear($keys);
    out(['recovery_code' => set_recovery_code((int) $u['id'])]);
}

function h_course_create(array $u): never
{
    need_role($u, 'dosen');
    $name = str(body(), 'name');
    if ($name === '') fail('Nama mata kuliah wajib diisi.');
    $code = gen_course_code(db());
    $id = insert('INSERT INTO courses (owner_id, name, code, created_at) VALUES (?,?,?,?)', [$u['id'], $name, $code, now_ms()]);
    out(['id' => (string) $id, 'code' => $code], 201);
}

function h_course_update(array $u, string $id): never
{
    need_role($u, 'dosen');
    $c = own_course($u, $id);
    $b = body();
    $name = array_key_exists('name', $b) ? str($b, 'name') : (string) $c['name'];
    if ($name === '') fail('Nama mata kuliah wajib diisi.');
    $code = (string) $c['code'];
    if (!empty($b['regenerate_code'])) {
        $code = gen_course_code(db());
    }
    q('UPDATE courses SET name = ?, code = ? WHERE id = ?', [$name, $code, $c['id']]);
    if ($name !== $c['name']) {
        notify_students((int) $c['id'], 'gray', 'Info', 'Nama mata kuliah diubah', $c['name'] . ' sekarang bernama ' . $name . '.');
    }
    out(['id' => (string) $c['id'], 'name' => $name, 'code' => $code]);
}

function h_course_delete(array $u, string $id): never
{
    need_role($u, 'dosen');
    $c = own_course($u, $id);
    notify_students((int) $c['id'], 'red', 'Info', 'Mata kuliah dihapus', $c['name'] . ' dihapus oleh dosen.');
    // tugas, pembagian, sesi join, dan pendaftaran ikut terhapus (ON DELETE CASCADE)
    q('DELETE FROM courses WHERE id = ?', [$c['id']]);
    out(['ok' => true]);
}

function h_enroll(array $u): never
{
    need_role($u, 'mahasiswa');
    $code = strtoupper(str(body(), 'code'));
    if ($code === '') fail('Masukkan kode mata kuliah.');

    // kode mata kuliah: masuk ke satu mata kuliah itu saja
    $c = one('SELECT * FROM courses WHERE code = ?', [$code]);
    if ($c) {
        if (one('SELECT 1 AS x FROM enrollments WHERE user_id = ? AND course_id = ?', [$u['id'], $c['id']])) {
            fail('Kamu sudah terdaftar di mata kuliah ini.', 409);
        }
        q('INSERT INTO enrollments (user_id, course_id, created_at) VALUES (?,?,?)', [$u['id'], $c['id'], now_ms()]);
        notify((int) $c['owner_id'], 'indigo', 'Info', 'Mahasiswa baru bergabung', $u['name'] . ' masuk ' . $c['name'] . '.');
        notify((int) $u['id'], 'green', 'Info', 'Mata kuliah ditambahkan', $c['name'] . ' berhasil ditambahkan.');
        out(['added' => [$c['name']]]);
    }

    // kode dosen lama (akun yang dibuat sebelum kode per mata kuliah): masuk ke semua matkul dosen itu
    $d = one('SELECT * FROM users WHERE lecturer_code = ? AND role = ?', [$code, 'dosen']);
    if (!$d) fail('Kode mata kuliah tidak ditemukan.', 404);
    $cs = all('SELECT * FROM courses WHERE owner_id = ? ORDER BY id', [$d['id']]);
    if (!$cs) fail('Dosen ini belum punya mata kuliah.', 404);
    $added = [];
    foreach ($cs as $c) {
        if (one('SELECT 1 AS x FROM enrollments WHERE user_id = ? AND course_id = ?', [$u['id'], $c['id']])) continue;
        q('INSERT INTO enrollments (user_id, course_id, created_at) VALUES (?,?,?)', [$u['id'], $c['id'], now_ms()]);
        $added[] = $c['name'];
        notify((int) $d['id'], 'indigo', 'Info', 'Mahasiswa baru bergabung', $u['name'] . ' masuk ' . $c['name'] . '.');
    }
    if (!$added) fail('Kamu sudah terdaftar di mata kuliah ini.', 409);
    notify((int) $u['id'], 'green', 'Info', 'Mata kuliah ditambahkan', 'Kode dosen berhasil diverifikasi.');
    out(['added' => $added]);
}

/** Baca pembagian yang dipilih dosen. null = tidak dipilih (tugas untuk seluruh kelas). */
function pick_draw(array $c, array $b, bool $defaultLatest): ?array
{
    if (array_key_exists('draw_id', $b)) {
        if ($b['draw_id'] === null || $b['draw_id'] === '') return null;
        $d = one('SELECT * FROM draws WHERE id = ? AND course_id = ?', [(int) $b['draw_id'], $c['id']]);
        if (!$d) fail('Pembagian kelompok tidak ditemukan.', 404);
        return $d;
    }
    return $defaultLatest ? one('SELECT * FROM draws WHERE course_id = ? ORDER BY id DESC LIMIT 1', [$c['id']]) : null;
}

function h_task_save(array $u): never
{
    need_role($u, 'dosen');
    $b = body();
    $c = own_course($u, $b['course_id'] ?? 0);
    $title = str($b, 'title');
    if ($title === '') fail('Nama tugas wajib diisi.');
    $deadline = parse_dt(str($b, 'deadline'));
    $note = str($b, 'note');
    if (one('SELECT 1 AS x FROM tasks WHERE course_id = ? AND LOWER(title) = ?', [$c['id'], mb_strtolower($title)])) {
        fail('Sudah ada tugas dengan nama itu. Buka tugasnya untuk mengedit.', 409);
    }
    $d = pick_draw($c, $b, true);
    $tid = insert(
        'INSERT INTO tasks (course_id, title, deadline, note, draw_id, created_at) VALUES (?,?,?,?,?,?)',
        [$c['id'], $title, $deadline, $note, $d ? $d['id'] : null, now_ms()]
    );
    seed_task_groups((int) $tid, (int) $c['id'], $d);
    notify_students((int) $c['id'], 'yellow', 'Deadline baru', $title, 'Deadline ' . short_dt($deadline));
    out(task_json(one('SELECT * FROM tasks WHERE id = ?', [$tid])), 201);
}

function task_for_owner(array $u, string $id): array
{
    need_role($u, 'dosen');
    $t = one('SELECT t.* FROM tasks t JOIN courses c ON c.id = t.course_id WHERE t.id = ? AND c.owner_id = ?', [(int) $id, $u['id']]);
    if (!$t) fail('Tugas tidak ditemukan.', 404);
    return $t;
}

function set_accept(array $t, int $idx, bool $v): void
{
    q(
        'UPDATE task_groups SET accepted = ?, accepted_at = ? WHERE task_id = ? AND idx = ?',
        [$v ? 1 : 0, $v ? now_ms() : null, $t['id'], $idx]
    );
    $members = task_members($t)[$idx] ?? [];
    foreach ($members as $m) {
        if ($v) {
            notify((int) $m['id'], 'green', 'Diterima', $t['title'] . ' diterima', 'Pengingat dan tanda telat dihentikan.');
        } else {
            notify((int) $m['id'], 'yellow', 'Info', $t['title'] . ' kembali aktif', 'Penerimaan dibatalkan dosen.');
        }
    }
}

function h_task_accept(array $u, string $id): never
{
    $t = task_for_owner($u, $id);
    $b = body();
    $idx = (int) ($b['group_index'] ?? -1);
    if (!one('SELECT 1 AS x FROM task_groups WHERE task_id = ? AND idx = ?', [$t['id'], $idx])) fail('Kelompok tidak ditemukan.', 404);
    set_accept($t, $idx, (bool) ($b['accepted'] ?? true));
    out(task_json($t));
}

function h_task_accept_all(array $u, string $id): never
{
    $t = task_for_owner($u, $id);
    foreach (all('SELECT idx FROM task_groups WHERE task_id = ? AND accepted = 0', [$t['id']]) as $g) {
        set_accept($t, (int) $g['idx'], true);
    }
    out(task_json($t));
}

function h_gacha(array $u): never
{
    need_role($u, 'dosen');
    $b = body();
    $c = own_course($u, $b['course_id'] ?? 0);
    $groups = $b['groups'] ?? null;
    if (!is_array($groups) || !$groups) fail('Data kelompok kosong.');
    $byNim = [];
    foreach (students_of((int) $c['id']) as $s) {
        $byNim[$s['nim']] = $s;
    }
    $total = 0;
    foreach ($groups as $g) {
        foreach (($g['members'] ?? []) as $nim) {
            $nim = is_array($nim) ? (string) ($nim['nim'] ?? '') : (string) $nim;
            // hanya mahasiswa yang punya akun dan sudah masuk kelas ini yang boleh digacha
            if (!isset($byNim[$nim])) fail('Ada mahasiswa yang belum terdaftar di mata kuliah ini.');
            $total++;
        }
    }
    if ($total === 0) fail('Belum ada mahasiswa terdaftar untuk dibagi.');
    $did = insert(
        'INSERT INTO draws (course_id, gacha, group_count, student_count, created_at) VALUES (?,?,?,?,?)',
        [$c['id'], 1, count($groups), $total, now_ms()]
    );
    foreach (array_values($groups) as $i => $g) {
        foreach (($g['members'] ?? []) as $nim) {
            $nim = is_array($nim) ? (string) ($nim['nim'] ?? '') : (string) $nim;
            if (!isset($byNim[$nim])) continue;
            $uid = (int) $byNim[$nim]['id'];
            q('INSERT INTO draw_members (draw_id, idx, name, user_id) VALUES (?,?,?,?)', [$did, $i, 'Kelompok ' . ($i + 1), $uid]);
            notify($uid, 'indigo', 'Hasil', 'Kamu masuk Kelompok ' . ($i + 1), 'Hasil gacha tersimpan di histori.');
        }
    }
    out(['id' => (string) $did], 201);
}

function h_gacha_update(array $u, string $id): never
{
    need_role($u, 'dosen');
    $d = one('SELECT d.* FROM draws d JOIN courses c ON c.id = d.course_id WHERE d.id = ? AND c.owner_id = ? AND d.gacha = 1', [(int) $id, $u['id']]);
    if (!$d) fail('Hasil gacha tidak ditemukan.', 404);
    if ((int) ($d['locked'] ?? 0) === 1) fail('Hasil ini dikunci. Buka kunci dulu untuk mengubah susunan.', 409);
    $groups = body()['groups'] ?? null;
    if (!is_array($groups) || !$groups) fail('Data kelompok kosong.');
    $byNim = [];
    foreach (students_of((int) $d['course_id']) as $s) {
        $byNim[$s['nim']] = $s;
    }
    foreach ($groups as $g) {
        foreach (($g['members'] ?? []) as $nim) {
            if (!isset($byNim[(string) $nim])) fail('Ada mahasiswa yang belum terdaftar di mata kuliah ini.');
        }
    }
    q('DELETE FROM draw_members WHERE draw_id = ?', [$d['id']]);
    foreach (array_values($groups) as $i => $g) {
        foreach (($g['members'] ?? []) as $nim) {
            $nim = (string) $nim;
            if (!isset($byNim[$nim])) continue;
            q('INSERT INTO draw_members (draw_id, idx, name, user_id) VALUES (?,?,?,?)', [$d['id'], $i, 'Kelompok ' . ($i + 1), (int) $byNim[$nim]['id']]);
        }
    }
    foreach (all('SELECT id FROM tasks WHERE draw_id = ?', [$d['id']]) as $tk) {
        foreach (array_values($groups) as $i => $g) {
            q('UPDATE task_groups SET size = ? WHERE task_id = ? AND idx = ?', [max(count($g['members'] ?? []), 1), $tk['id'], $i]);
        }
    }
    // ketua yang sudah tidak ada di kelompoknya dilepas
    $gl = array_values($groups);
    foreach (all('SELECT * FROM group_meta WHERE draw_id = ? AND leader_nim IS NOT NULL', [$d['id']]) as $gm) {
        $still = false;
        foreach (($gl[(int) $gm['idx']]['members'] ?? []) as $nim) {
            if ((string) $nim === (string) $gm['leader_nim']) $still = true;
        }
        if (!$still) {
            q('UPDATE group_meta SET leader_nim = NULL WHERE draw_id = ? AND idx = ?', [$d['id'], $gm['idx']]);
        }
    }
    out(['ok' => true]);
}

function h_session_create(array $u): never
{
    need_role($u, 'dosen');
    $b = body();
    $c = own_course($u, $b['course_id'] ?? 0);
    $n = (int) ($b['group_count'] ?? 0);
    $cap = (int) ($b['capacity'] ?? 0);
    $ends = (int) ($b['ends_at'] ?? 0);
    if ($n < 1 || $cap < 1) fail('Jumlah kelompok dan kapasitas harus lebih dari 0.');
    if ($ends <= now_ms()) fail('Batas waktu harus di masa depan.');
    do {
        $pin = (string) random_int(100000, 999999);
    } while (one('SELECT 1 AS x FROM join_sessions WHERE pin = ? AND ends_at > ?', [$pin, now_ms()]));
    $sid = insert(
        'INSERT INTO join_sessions (course_id, pin, capacity, group_count, ends_at, created_at) VALUES (?,?,?,?,?,?)',
        [$c['id'], $pin, $cap, $n, $ends, now_ms()]
    );
    insert(
        'INSERT INTO draws (course_id, gacha, group_count, student_count, session_id, created_at) VALUES (?,?,?,?,?,?)',
        [$c['id'], 0, $n, count(students_of((int) $c['id'])), $sid, now_ms()]
    );
    notify_students((int) $c['id'], 'red', 'Baru', 'Sesi Join Kelompok dibuka', 'Masukkan PIN dari dosen untuk join.');
    out(['id' => (string) $sid, 'pin' => $pin], 201);
}

function h_session_verify(array $u): never
{
    need_role($u, 'mahasiswa');
    $pin = str(body(), 'pin');
    $rows = all('SELECT * FROM join_sessions WHERE pin = ? ORDER BY id DESC', [$pin]);
    if (!$rows) fail('PIN salah. Tanyakan lagi ke dosenmu.', 404);
    foreach ($rows as $s) {
        if (one('SELECT 1 AS x FROM enrollments WHERE user_id = ? AND course_id = ?', [$u['id'], $s['course_id']])) {
            if (!one('SELECT 1 AS x FROM session_verified WHERE session_id = ? AND user_id = ?', [$s['id'], $u['id']])) {
                q('INSERT INTO session_verified (session_id, user_id) VALUES (?,?)', [$s['id'], $u['id']]);
            }
            out(['ok' => true, 'session_id' => (string) $s['id']]);
        }
    }
    fail('PIN ini untuk mata kuliah yang belum kamu ikuti.', 403);
}

function h_session_join(array $u): never
{
    need_role($u, 'mahasiswa');
    $b = body();
    $s = one('SELECT * FROM join_sessions WHERE id = ?', [(int) ($b['session_id'] ?? 0)]);
    if (!$s || !one('SELECT 1 AS x FROM session_verified WHERE session_id = ? AND user_id = ?', [$s['id'], $u['id']])) {
        fail('Verifikasi PIN dulu.', 403);
    }
    if ((int) $s['ends_at'] <= now_ms()) fail('Waktu pemilihan sudah berakhir.', 410);
    $idx = (int) ($b['group_index'] ?? -1);
    if ($idx < 0 || $idx >= (int) $s['group_count']) fail('Kelompok tidak ditemukan.', 404);

    $mine = one('SELECT idx FROM session_members WHERE session_id = ? AND user_id = ?', [$s['id'], $u['id']]);
    if ($mine && (int) $mine['idx'] === $idx) out(['ok' => true]);
    $cnt = one('SELECT COUNT(*) AS c FROM session_members WHERE session_id = ? AND idx = ?', [$s['id'], $idx]);
    if ((int) $cnt['c'] >= (int) $s['capacity']) fail('Kelompok sudah penuh.', 409);

    if ($mine) {
        q('UPDATE session_members SET idx = ?, joined_at = ? WHERE session_id = ? AND user_id = ?', [$idx, now_ms(), $s['id'], $u['id']]);
    } else {
        q('INSERT INTO session_members (session_id, user_id, idx, joined_at) VALUES (?,?,?,?)', [$s['id'], $u['id'], $idx, now_ms()]);
    }
    notify((int) $u['id'], 'indigo', 'Hasil', 'Kamu masuk Kelompok ' . ($idx + 1), 'Pilihan kelompokmu tersimpan di histori.');
    out(['ok' => true]);
}

function h_group_link(array $u): never
{
    $b = body();
    $cid = (int) ($b['course_id'] ?? 0);
    $ok = $u['role'] === 'dosen'
        ? one('SELECT 1 AS x FROM courses WHERE id = ? AND owner_id = ?', [$cid, $u['id']])
        : one('SELECT 1 AS x FROM enrollments WHERE course_id = ? AND user_id = ?', [$cid, $u['id']]);
    if (!$ok) fail('Mata kuliah tidak ditemukan.', 404);
    $name = str($b, 'group_name');
    $link = str($b, 'link');
    if (one('SELECT 1 AS x FROM group_links WHERE course_id = ? AND group_name = ?', [$cid, $name])) {
        q('UPDATE group_links SET link = ? WHERE course_id = ? AND group_name = ?', [$link, $cid, $name]);
    } else {
        q('INSERT INTO group_links (course_id, group_name, link) VALUES (?,?,?)', [$cid, $name, $link]);
    }
    out(['ok' => true]);
}

// ------------------------------------------------------------------ kelola mahasiswa
function unenroll(int $courseId, array $student): void
{
    $uid = (int) $student['id'];
    q('DELETE FROM enrollments WHERE user_id = ? AND course_id = ?', [$uid, $courseId]);
    q('DELETE FROM draw_members WHERE user_id = ? AND draw_id IN (SELECT id FROM draws WHERE course_id = ?)', [$uid, $courseId]);
    q('DELETE FROM session_members WHERE user_id = ? AND session_id IN (SELECT id FROM join_sessions WHERE course_id = ?)', [$uid, $courseId]);
    q('DELETE FROM session_verified WHERE user_id = ? AND session_id IN (SELECT id FROM join_sessions WHERE course_id = ?)', [$uid, $courseId]);
    q('DELETE FROM attendance WHERE user_id = ? AND course_id = ?', [$uid, $courseId]);
    q('UPDATE group_meta SET leader_nim = NULL WHERE leader_nim = ? AND draw_id IN (SELECT id FROM draws WHERE course_id = ?)', [$student['nim'], $courseId]);
}

function student_in_course(array $c, string $nim): array
{
    $s = one(
        'SELECT u.* FROM users u JOIN enrollments e ON e.user_id = u.id
         WHERE e.course_id = ? AND u.nim = ? AND u.role = ?',
        [$c['id'], $nim, 'mahasiswa']
    );
    if (!$s) fail('Mahasiswa tidak ditemukan di mata kuliah ini.', 404);
    return $s;
}

function h_course_kick(array $u, string $id): never
{
    need_role($u, 'dosen');
    $c = own_course($u, $id);
    $s = student_in_course($c, str(body(), 'nim'));
    unenroll((int) $c['id'], $s);
    notify((int) $s['id'], 'red', 'Info', 'Dikeluarkan dari mata kuliah', 'Kamu dikeluarkan dari ' . $c['name'] . ' oleh dosen.');
    out(['ok' => true]);
}

function h_course_leave(array $u, string $id): never
{
    need_role($u, 'mahasiswa');
    $c = one(
        'SELECT c.* FROM courses c JOIN enrollments e ON e.course_id = c.id WHERE c.id = ? AND e.user_id = ?',
        [(int) $id, $u['id']]
    );
    if (!$c) fail('Kamu tidak terdaftar di mata kuliah ini.', 404);
    unenroll((int) $c['id'], $u);
    notify((int) $c['owner_id'], 'gray', 'Info', 'Mahasiswa keluar', $u['name'] . ' keluar dari ' . $c['name'] . '.');
    out(['ok' => true]);
}

/** Bantuan lupa password: dosen membuat password sementara untuk mahasiswa di kelasnya. */
function h_student_reset(array $u, string $id): never
{
    need_role($u, 'dosen');
    $c = own_course($u, $id);
    $s = student_in_course($c, str(body(), 'nim'));
    $chars = 'abcdefghijkmnpqrstuvwxyz23456789';
    $pw = '';
    for ($i = 0; $i < 8; $i++) {
        $pw .= $chars[random_int(0, strlen($chars) - 1)];
    }
    q(
        'UPDATE users SET password_hash = ?, failed_logins = 0, lock_until = NULL, reset_requested_at = NULL WHERE id = ?',
        [password_hash($pw, PASSWORD_DEFAULT), $s['id']]
    );
    revoke_sessions((int) $s['id']);
    throttle_clear(throttle_keys('login', strtolower((string) $s['email'])));
    out(['password' => $pw, 'name' => $s['name']]);
}

/**
 * Lupa kata sandi (tanpa login): meminta dosen mata kuliah si mahasiswa membuat kata sandi sementara.
 * Jawabannya selalu sama supaya orang lain tidak bisa menebak email mana yang terdaftar.
 */
function h_forgot(): never
{
    $email = strtolower(str(body(), 'email'));
    $u = $email === '' ? null : one('SELECT * FROM users WHERE email = ?', [$email]);
    if ($u && $u['role'] === 'mahasiswa') {
        $now = now_ms();
        if ($now - (int) ($u['reset_requested_at'] ?? 0) > 10 * 60000) {
            q('UPDATE users SET reset_requested_at = ? WHERE id = ?', [$now, $u['id']]);
            $owners = all(
                'SELECT DISTINCT c.owner_id FROM enrollments e JOIN courses c ON c.id = e.course_id WHERE e.user_id = ?',
                [$u['id']]
            );
            foreach ($owners as $o) {
                notify((int) $o['owner_id'], 'yellow', 'Info', 'Permintaan reset kata sandi',
                    $u['name'] . ' (NIM ' . $u['nim'] . ') lupa kata sandi. Buka Data Mahasiswa lalu pilih Reset password.');
            }
        }
    }
    out(['ok' => true]);
}

// ------------------------------------------------------------------ foto profil
/** Foto boleh dilihat oleh pemiliknya, atau orang yang satu mata kuliah dengannya (dosen maupun mahasiswa). */
function can_see_avatar(array $viewer, int $targetId): bool
{
    if ((int) $viewer['id'] === $targetId) return true;
    return (bool) one(
        'SELECT 1 AS x FROM courses c
         LEFT JOIN enrollments ev ON ev.course_id = c.id AND ev.user_id = ?
         LEFT JOIN enrollments et ON et.course_id = c.id AND et.user_id = ?
         WHERE (c.owner_id = ? OR ev.user_id IS NOT NULL) AND (c.owner_id = ? OR et.user_id IS NOT NULL) LIMIT 1',
        [$viewer['id'], $targetId, $viewer['id'], $targetId]
    );
}

function h_avatar_set(array $u): never
{
    $raw = (string) (body()['image'] ?? '');
    $raw = preg_replace('#^data:image/\w+;base64,#', '', $raw);
    $bin = base64_decode((string) $raw, true);
    if ($bin === false || $bin === '') fail('Foto tidak valid.');
    if (strlen($bin) > 400000) fail('Foto terlalu besar (maksimal 400 KB).');
    $info = @getimagesizefromstring($bin);
    if (!$info || !in_array($info[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, IMAGETYPE_WEBP], true)) {
        fail('Format foto harus JPG, PNG, atau WEBP.');
    }
    $v = now_ms();
    q('UPDATE users SET avatar = ?, avatar_v = ? WHERE id = ?', [base64_encode($bin), $v, $u['id']]);
    out(['avatar' => avatar_path($u['id'], $v)]);
}

function h_avatar_delete(array $u): never
{
    q('UPDATE users SET avatar = NULL, avatar_v = NULL WHERE id = ?', [$u['id']]);
    out(['ok' => true]);
}

function h_avatar_get(array $viewer, string $id): never
{
    $t = one('SELECT id, avatar FROM users WHERE id = ?', [(int) $id]);
    if (!$t || !$t['avatar'] || !can_see_avatar($viewer, (int) $t['id'])) {
        http_response_code(404);
        exit;
    }
    $bin = base64_decode($t['avatar']);
    $info = @getimagesizefromstring($bin);
    header('Content-Type: ' . ($info['mime'] ?? 'image/jpeg'));
    header('Cache-Control: private, max-age=604800');
    header('Content-Length: ' . strlen($bin));
    echo $bin;
    exit;
}

function h_password(array $u): never
{
    $b = body();
    $old = (string) ($b['old_password'] ?? '');
    $new = (string) ($b['new_password'] ?? '');
    if (!password_verify($old, $u['password_hash'])) fail('Password lama salah.', 403);
    if (strlen($new) < 6) fail('Password baru minimal 6 karakter.');
    if ($new === $old) fail('Password baru harus berbeda dari yang lama.');
    q('UPDATE users SET password_hash = ? WHERE id = ?', [password_hash($new, PASSWORD_DEFAULT), $u['id']]);
    revoke_sessions((int) $u['id']);
    $tok = new_token((int) $u['id']); // sesi di perangkat lain otomatis keluar
    notify((int) $u['id'], 'green', 'Info', 'Password diubah', 'Sesi di perangkat lain telah keluar.');
    out(['token' => $tok]);
}

// ------------------------------------------------------------------ kehadiran
function h_attendance(array $u): never
{
    need_role($u, 'dosen');
    $b = body();
    $c = own_course($u, $b['course_id'] ?? 0);
    $day = str($b, 'day');
    if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $day)) fail('Tanggal tidak valid.');
    $entries = $b['entries'] ?? null;
    if (!is_array($entries) || !$entries) fail('Data kehadiran kosong.');
    $byNim = [];
    foreach (students_of((int) $c['id']) as $s) {
        $byNim[$s['nim']] = $s;
    }
    foreach ($entries as $e) {
        $nim = (string) ($e['nim'] ?? '');
        $st = (string) ($e['status'] ?? '');
        if (!in_array($st, ['hadir', 'izin', 'sakit'], true)) fail('Status kehadiran tidak valid.');
        if (!isset($byNim[$nim])) continue;
        $uid = (int) $byNim[$nim]['id'];
        q('DELETE FROM attendance WHERE course_id = ? AND user_id = ? AND day = ?', [$c['id'], $uid, $day]);
        if ($st !== 'hadir') {
            q('INSERT INTO attendance (course_id, user_id, day, status) VALUES (?,?,?,?)', [$c['id'], $uid, $day, $st]);
        }
    }
    out(['ok' => true]);
}

// ------------------------------------------------------------------ tugas: ubah & hapus
function h_task_update(array $u, string $id): never
{
    $t = task_for_owner($u, $id);
    $b = body();
    $title = str($b, 'title');
    if ($title === '') fail('Nama tugas wajib diisi.');
    $deadline = parse_dt(str($b, 'deadline'));
    $note = str($b, 'note');
    if (one('SELECT 1 AS x FROM tasks WHERE course_id = ? AND LOWER(title) = ? AND id <> ?', [$t['course_id'], mb_strtolower($title), $t['id']])) {
        fail('Sudah ada tugas dengan nama itu.', 409);
    }
    q('UPDATE tasks SET title = ?, deadline = ?, note = ? WHERE id = ?', [$title, $deadline, $note, $t['id']]);
    $detail = 'Deadline ' . short_dt($deadline);
    if (array_key_exists('draw_id', $b)) {
        $c = one('SELECT * FROM courses WHERE id = ?', [$t['course_id']]);
        $d = pick_draw($c, $b, false);
        $newId = $d ? (int) $d['id'] : null;
        if ($newId !== ($t['draw_id'] ? (int) $t['draw_id'] : null)) {
            q('UPDATE tasks SET draw_id = ? WHERE id = ?', [$newId, $t['id']]);
            seed_task_groups((int) $t['id'], (int) $t['course_id'], $d); // penerimaan dimulai dari nol
            $detail .= ' · kelompok tugas diubah';
        }
    }
    notify_students((int) $t['course_id'], 'yellow', 'Tugas diperbarui', $title, $detail);
    out(task_json(one('SELECT * FROM tasks WHERE id = ?', [$t['id']])));
}

function h_task_delete(array $u, string $id): never
{
    $t = task_for_owner($u, $id);
    notify_students((int) $t['course_id'], 'gray', 'Info', 'Tugas dihapus', $t['title'] . ' dihapus oleh dosen.');
    q('DELETE FROM tasks WHERE id = ?', [$t['id']]);
    out(['ok' => true]);
}

// ------------------------------------------------------------------ hasil pembagian: hapus, kunci, nama & ketua
function own_draw(array $u, string $id): array
{
    need_role($u, 'dosen');
    $d = one('SELECT d.* FROM draws d JOIN courses c ON c.id = d.course_id WHERE d.id = ? AND c.owner_id = ?', [(int) $id, $u['id']]);
    if (!$d) fail('Hasil pembagian tidak ditemukan.', 404);
    return $d;
}

function h_draw_delete(array $u, string $id): never
{
    $d = own_draw($u, $id);
    $c = one('SELECT name FROM courses WHERE id = ?', [$d['course_id']]);
    foreach (draw_members_map($d) as $members) {
        foreach ($members as $m) {
            notify((int) $m['id'], 'gray', 'Info', 'Hasil pembagian dihapus', 'Pembagian kelompok ' . ($c['name'] ?? '') . ' dihapus oleh dosen.');
        }
    }
    foreach (all('SELECT id FROM tasks WHERE draw_id = ?', [$d['id']]) as $tk) {
        q('UPDATE tasks SET draw_id = NULL WHERE id = ?', [$tk['id']]);
        seed_task_groups((int) $tk['id'], (int) $d['course_id'], null);
    }
    q('DELETE FROM draws WHERE id = ?', [$d['id']]);
    if ($d['session_id']) {
        q('DELETE FROM join_sessions WHERE id = ?', [$d['session_id']]);
    }
    out(['ok' => true]);
}

function h_draw_lock(array $u, string $id): never
{
    $d = own_draw($u, $id);
    $v = !empty(body()['locked']) ? 1 : 0;
    q('UPDATE draws SET locked = ? WHERE id = ?', [$v, $d['id']]);
    out(['locked' => $v === 1]);
}

function h_draw_meta(array $u, string $id): never
{
    $d = own_draw($u, $id);
    if ((int) $d['gacha'] !== 1) fail('Hanya hasil gacha yang bisa diberi nama dan ketua.');
    $b = body();
    $idx = (int) ($b['idx'] ?? -1);
    $map = draw_members_map($d);
    if (!isset($map[$idx])) fail('Kelompok tidak ditemukan.', 404);

    $row = one('SELECT * FROM group_meta WHERE draw_id = ? AND idx = ?', [$d['id'], $idx]);
    $title = $row['title'] ?? null;
    $leader = $row['leader_nim'] ?? null;
    $newLeader = null;

    if (array_key_exists('title', $b)) {
        $t = str($b, 'title');
        if (mb_strlen($t) > 40) fail('Nama kelompok maksimal 40 karakter.');
        $title = $t === '' ? null : $t;
    }
    if (array_key_exists('leader_nim', $b)) {
        $ln = trim((string) $b['leader_nim']);
        if ($ln === '') {
            $leader = null;
        } else {
            $found = null;
            foreach ($map[$idx] as $m) {
                if ((string) $m['nim'] === $ln) $found = $m;
            }
            if (!$found) fail('Ketua harus anggota kelompok itu.');
            if ($leader !== $ln) $newLeader = $found;
            $leader = $ln;
        }
    }
    if ($row) {
        q('UPDATE group_meta SET title = ?, leader_nim = ? WHERE draw_id = ? AND idx = ?', [$title, $leader, $d['id'], $idx]);
    } else {
        q('INSERT INTO group_meta (draw_id, idx, title, leader_nim) VALUES (?,?,?,?)', [$d['id'], $idx, $title, $leader]);
    }
    if ($newLeader) {
        notify((int) $newLeader['id'], 'indigo', 'Info', 'Kamu ditunjuk jadi ketua', $title ?? ('Kelompok ' . ($idx + 1)));
    }
    out(['ok' => true]);
}

// ------------------------------------------------------------------ router
$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
$path = '/' . trim((string) preg_replace('#^.*?/api(?=/|$)#', '', $path), '/');
$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$route = "$method $path";

switch (true) {
    case $route === 'GET /' || $route === 'GET /health':
        out(['ok' => true, 'app' => 'Teman Kelompok API']);
    case $route === 'POST /register':
        h_register();
    case $route === 'POST /login':
        h_login();
    case $route === 'POST /auth/forgot':
        h_forgot();
    case $route === 'POST /auth/recover':
        h_recover();
}

$user = auth();

switch (true) {
    case $route === 'GET /sync':
        out(build_sync($user));
    case $route === 'POST /courses':
        h_course_create($user);
    case (bool) preg_match('#^POST /courses/(\d+)/update$#', $route, $m):
        h_course_update($user, $m[1]);
    case (bool) preg_match('#^POST /courses/(\d+)/delete$#', $route, $m):
        h_course_delete($user, $m[1]);
    case (bool) preg_match('#^POST /courses/(\d+)/leave$#', $route, $m):
        h_course_leave($user, $m[1]);
    case (bool) preg_match('#^POST /courses/(\d+)/kick$#', $route, $m):
        h_course_kick($user, $m[1]);
    case (bool) preg_match('#^POST /courses/(\d+)/reset-password$#', $route, $m):
        h_student_reset($user, $m[1]);
    case $route === 'POST /attendance':
        h_attendance($user);
    case $route === 'POST /account/password':
        h_password($user);
    case $route === 'POST /account/recovery':
        h_recovery_regen($user);
    case $route === 'POST /logout':
        h_logout($user);
    case $route === 'POST /account/avatar':
        h_avatar_set($user);
    case $route === 'POST /account/avatar/delete':
        h_avatar_delete($user);
    case (bool) preg_match('#^GET /avatar/(\\d+)$#', $route, $m):
        h_avatar_get($user, $m[1]);
    case (bool) preg_match('#^POST /tasks/(\d+)/update$#', $route, $m):
        h_task_update($user, $m[1]);
    case (bool) preg_match('#^POST /tasks/(\d+)/delete$#', $route, $m):
        h_task_delete($user, $m[1]);
    case (bool) preg_match('#^POST /draws/(\d+)/delete$#', $route, $m):
        h_draw_delete($user, $m[1]);
    case (bool) preg_match('#^POST /draws/(\d+)/lock$#', $route, $m):
        h_draw_lock($user, $m[1]);
    case (bool) preg_match('#^POST /draws/(\d+)/meta$#', $route, $m):
        h_draw_meta($user, $m[1]);
    case $route === 'POST /enroll':
        h_enroll($user);
    case $route === 'POST /tasks':
        h_task_save($user);
    case $route === 'POST /gacha':
        h_gacha($user);
    case (bool) preg_match('#^POST /gacha/(\d+)$#', $route, $m):
        h_gacha_update($user, $m[1]);
    case $route === 'POST /sessions':
        h_session_create($user);
    case $route === 'POST /sessions/verify':
        h_session_verify($user);
    case $route === 'POST /sessions/join':
        h_session_join($user);
    case $route === 'POST /group-links':
        h_group_link($user);
    case $route === 'POST /notifications/read':
        q('UPDATE notifications SET is_read = 1 WHERE user_id = ?', [$user['id']]);
        out(['ok' => true]);
    case (bool) preg_match('#^POST /tasks/(\d+)/accept$#', $route, $m):
        h_task_accept($user, $m[1]);
    case (bool) preg_match('#^POST /tasks/(\d+)/accept-all$#', $route, $m):
        h_task_accept_all($user, $m[1]);
}

fail('Endpoint tidak ditemukan.', 404);
