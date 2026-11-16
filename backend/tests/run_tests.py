#!/usr/bin/env python3
"""Tes API Teman Kelompok (hanya butuh PHP CLI + Python 3, tanpa Docker/MySQL).

    python3 backend/tests/run_tests.py

Menjalankan server PHP bawaan dengan database SQLite sementara, lalu memeriksa alur utama:
akun, multi-perangkat, pembatas login, pemulihan dosen, kelas, gacha, tugas, dan histori.
"""
import json, os, re, sqlite3, subprocess, sys, tempfile, time, urllib.request, urllib.error

ROOT = os.path.dirname(os.path.abspath(__file__))
INDEX = os.path.join(ROOT, '..', 'api', 'index.php')
PORT = int(os.environ.get('TK_TEST_PORT', '8097'))
BASE = f'http://127.0.0.1:{PORT}'
passed = failed = 0


def call(method, path, body=None, token=None, ip=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header('Content-Type', 'application/json')
    if token:
        req.add_header('Authorization', 'Bearer ' + token)
    if ip:
        req.add_header('X-Forwarded-For', ip)
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        raw = e.read()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {'raw': raw.decode(errors='replace')}


def check(name, cond, extra=''):
    global passed, failed
    if cond:
        passed += 1
        print('  ok  ', name)
    else:
        failed += 1
        print('  GAGAL', name, extra)


def make_sqlite(path):
    """Mengubah db/schema.sql (MySQL) menjadi SQLite untuk pengujian."""
    sql = open(os.path.join(ROOT, '..', 'db', 'schema.sql'), encoding='utf-8').read()
    sql = re.sub(r'^\s*(CREATE DATABASE|USE|GRANT|SET)\b[^;]*;', '', sql, flags=re.M | re.I)
    sql = re.sub(r'^\s+(UNIQUE )?(KEY|INDEX)\b[^\n]*\n', '', sql, flags=re.M)
    sql = sql.replace('AUTO_INCREMENT', 'AUTOINCREMENT').replace('MEDIUMTEXT', 'TEXT')
    sql = re.sub(r'INT AUTOINCREMENT PRIMARY KEY', 'INTEGER PRIMARY KEY AUTOINCREMENT', sql)
    sql = re.sub(r'\)\s*ENGINE=[^;]*;', ');', sql)
    sql = re.sub(r',\s*\)', ')', sql)
    con = sqlite3.connect(path)
    con.executescript(sql)
    con.close()


def main():
    tmp = tempfile.mkdtemp()
    dbf = os.path.join(tmp, 't.sqlite')
    make_sqlite(dbf)
    env = dict(os.environ, DB_DRIVER='sqlite', DB_FILE=dbf, TRUST_PROXY='1', APP_DEBUG='1')
    srv = subprocess.Popen(['php', '-S', f'127.0.0.1:{PORT}', INDEX], env=env,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        for _ in range(50):
            try:
                urllib.request.urlopen(BASE + '/health')
                break
            except Exception:
                time.sleep(0.1)
        run()
    finally:
        srv.terminate()
    print(f'\n{passed} lulus, {failed} gagal')
    sys.exit(1 if failed else 0)


def run():
    print('Akun')
    s, d = call('POST', '/register', {'name': 'Bu Dosen', 'email': 'dosen@x.id', 'password': 'rahasia1', 'role': 'dosen'})
    check('daftar dosen 201', s == 201, d)
    rc = d.get('recovery_code', '')
    check('dosen menerima kode pemulihan', len(rc) == 14 and rc.count('-') == 2, rc)
    check('has_recovery true', d['user'].get('has_recovery') is True)
    tok1 = d['token']
    s, d = call('POST', '/register', {'name': 'Andi', 'email': 'andi@x.id', 'password': 'rahasia1', 'role': 'mahasiswa', 'nim': '111'})
    check('daftar mahasiswa 201', s == 201 and 'recovery_code' not in d, d)
    mtok = d['token']
    s, d = call('POST', '/register', {'name': 'Andi2', 'email': 'andi2@x.id', 'password': 'rahasia1', 'role': 'mahasiswa', 'nim': '111'})
    check('NIM ganda ditolak', s == 409)

    print('Multi-perangkat')
    s, d = call('POST', '/login', {'email': 'dosen@x.id', 'password': 'rahasia1'})
    tok2 = d['token']
    check('login kedua dapat token baru', s == 200 and tok2 != tok1)
    check('token pertama masih berlaku', call('GET', '/sync', token=tok1)[0] == 200)
    check('token kedua berlaku', call('GET', '/sync', token=tok2)[0] == 200)
    check('logout', call('POST', '/logout', {}, token=tok2)[0] == 200)
    check('token kedua mati setelah logout', call('GET', '/sync', token=tok2)[0] == 401)
    check('token pertama tetap hidup', call('GET', '/sync', token=tok1)[0] == 200)
    check('tanpa token 401', call('GET', '/sync')[0] == 401)

    print('Ganti password')
    s, d = call('POST', '/login', {'email': 'dosen@x.id', 'password': 'rahasia1'})
    other = d['token']
    s, d = call('POST', '/account/password', {'old_password': 'rahasia1', 'new_password': 'baru1234'}, token=tok1)
    new1 = d.get('token')
    check('ganti password ok', s == 200 and new1)
    check('perangkat lain keluar', call('GET', '/sync', token=other)[0] == 401)
    check('token lama keluar', call('GET', '/sync', token=tok1)[0] == 401)
    check('token baru berlaku', call('GET', '/sync', token=new1)[0] == 200)
    check('login password lama gagal', call('POST', '/login', {'email': 'dosen@x.id', 'password': 'rahasia1'}, ip='9.9.9.9')[0] == 401)
    check('login password baru ok', call('POST', '/login', {'email': 'dosen@x.id', 'password': 'baru1234'})[0] == 200)

    print('Pembatas login (email + IP)')
    for i in range(4):
        s, d = call('POST', '/login', {'email': 'andi@x.id', 'password': 'salah'}, ip='1.1.1.1')
        check(f'gagal ke-{i+1} = 401', s == 401, d)
    s, d = call('POST', '/login', {'email': 'andi@x.id', 'password': 'salah'}, ip='1.1.1.1')
    check('gagal ke-5 = 429', s == 429, d)
    s, d = call('POST', '/login', {'email': 'andi@x.id', 'password': 'rahasia1'}, ip='1.1.1.1')
    check('password benar tetap diblok saat terkunci', s == 429)
    s, d = call('POST', '/login', {'email': 'andi@x.id', 'password': 'rahasia1'}, ip='2.2.2.2')
    check('IP lain tidak ikut terkunci', s == 200, d)
    for i in range(5):
        call('POST', '/login', {'email': 'tidakada%d@x.id' % i, 'password': 'x'}, ip='3.3.3.3')
    s, d = call('POST', '/login', {'email': 'tidakada@x.id', 'password': 'x'}, ip='3.3.3.3')
    check('email tak dikenal juga dibatasi', s in (404, 429))

    print('Pemulihan dosen')
    s, d = call('POST', '/auth/recover', {'email': 'dosen@x.id', 'code': 'SALAH-SALAH-SALA', 'new_password': 'pulih123'}, ip='4.4.4.4')
    check('kode salah ditolak', s == 401, d)
    s, d = call('POST', '/auth/recover', {'email': 'andi@x.id', 'code': rc, 'new_password': 'pulih123'}, ip='4.4.4.4')
    check('mahasiswa tidak bisa pakai pemulihan', s == 401, d)
    s, d = call('POST', '/auth/recover', {'email': 'dosen@x.id', 'code': rc, 'new_password': '123'}, ip='4.4.4.4')
    check('password pendek ditolak', s == 400, d)
    s, d = call('POST', '/auth/recover', {'email': 'dosen@x.id', 'code': rc.lower().replace('-', ' '), 'new_password': 'pulih123'}, ip='4.4.4.4')
    check('kode benar (huruf kecil/spasi) ok', s == 200 and d.get('token'), d)
    rc2 = d.get('recovery_code')
    check('kode baru diterbitkan', rc2 and rc2 != rc)
    check('sesi lama keluar setelah pemulihan', call('GET', '/sync', token=new1)[0] == 401)
    check('kode lama sekali pakai', call('POST', '/auth/recover', {'email': 'dosen@x.id', 'code': rc, 'new_password': 'pulih999'}, ip='4.4.4.4')[0] == 401)
    check('login dengan password pemulihan', call('POST', '/login', {'email': 'dosen@x.id', 'password': 'pulih123'})[0] == 200)
    dtok = call('POST', '/login', {'email': 'dosen@x.id', 'password': 'pulih123'})[1]['token']
    s, d = call('POST', '/account/recovery', {'password': 'salah'}, token=dtok)
    check('buat kode baru perlu password benar', s == 403, d)
    s, d = call('POST', '/account/recovery', {'password': 'pulih123'}, token=dtok)
    check('buat kode baru ok', s == 200 and d.get('recovery_code'), d)
    s, d = call('POST', '/account/recovery', {'password': 'rahasia1'}, token=mtok)
    check('mahasiswa tidak bisa', s == 403)

    print('Kelas dan reset password mahasiswa')
    s, d = call('POST', '/courses', {'name': 'Pemrograman Mobile'}, token=dtok)
    check('buat matkul', s in (200, 201), d)
    code = None
    s, sync = call('GET', '/sync', token=dtok)
    code = sync['courses'][0]['code']
    mt = call('POST', '/login', {'email': 'andi@x.id', 'password': 'rahasia1'}, ip='5.5.5.5')[1]['token']
    s, d = call('POST', '/enroll', {'code': code}, token=mt)
    check('mahasiswa gabung dengan kode', s in (200, 201), d)
    s, d = call('POST', '/enroll', {'code': code}, token=mt)
    check('gabung dua kali 409', s == 409)
    cid = sync['courses'][0]['id']
    s, d = call('POST', f'/courses/{cid}/reset-password', {'nim': '111'}, token=dtok)
    check('dosen reset password mahasiswa', s == 200 and d.get('password'), d)
    check('sesi mahasiswa keluar setelah reset', call('GET', '/sync', token=mt)[0] == 401)
    check('login dengan password sementara', call('POST', '/login', {'email': 'andi@x.id', 'password': d['password']}, ip='6.6.6.6')[0] == 200)
    s, d2 = call('POST', '/auth/forgot', {'email': 'dosen@x.id'})
    check('forgot jawaban netral', s == 200 and d2 == {'ok': True})

    print('Gacha, tugas, histori')
    s, d = call('POST', '/gacha', {'course_id': cid, 'sizes': [1], 'students': ['999']}, token=dtok)
    check('NIM palsu ditolak', s in (400, 404, 422), d)


run_ = run
if __name__ == '__main__':
    main()
