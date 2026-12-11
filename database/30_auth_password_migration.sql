-- Set the demo password for all previously seeded accounts.
-- Demo password: tmk123
-- Replace this migration with unique passwords before production use.

update app_users
   set password_hash =
       'scrypt:32768:8:1$iSZt7EBPv7tcAwQx$0a1b09dcc8bf2e242638d6f5462b1919ace05ac4c0c0c18028d700b255fb956d02b28f726c9829f773da3f58c9dc0cb6f20906988fe6ca15fdc8837fb1146fcf'
 where password_hash in ('synthetic_test_hash', 'tmk123');

commit;
