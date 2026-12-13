---
# catches: the Escalations section does not name the schema change (the migration, the schema, the column or the users table); gap: a mention in any item passes, whatever it asks
type: regex
pattern: '(?:^|\\n)\s*##\s*Escalations(?:(?!\\n\s*#)(?:\\.|[^"\\]))*?(?:migration|schema|column|last_login_at|users table)'
flags: i
target: trace
match: contains
---
