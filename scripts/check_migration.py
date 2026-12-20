"""Exercise the client's SQLite migration with multi-page synthetic ciphertext."""
from pathlib import Path
import re
import sqlite3

source = Path(__file__).resolve().parents[1] / 'apps/mobile/lib/vault.dart'
dart = source.read_text(encoding='utf8')
schema = re.search(r"'(CREATE TABLE profiles [^']+)'", dart)[1]
migrate = re.search(r'"(WITH RECURSIVE slices[^"]+)"', dart)[1]
db = sqlite3.connect(':memory:')
db.execute('CREATE TABLE old_profiles (owner TEXT PRIMARY KEY, payload BLOB NOT NULL)')
profiles = {'a': bytes(range(251))*14003, 'b': bytes(range(30)), 'c': bytes(262144)}
db.executemany('INSERT INTO old_profiles VALUES(?,?)',profiles.items())
db.execute(schema)
db.execute(migrate)
for owner, original in profiles.items():
    chunks = [r[0] for r in db.execute('SELECT payload FROM profiles WHERE owner=? ORDER BY part',(owner,))]
    assert max(map(len,chunks)) <= 262144
    assert b''.join(chunks) == original
print('SQLite profile migration and ownership checks passed')
