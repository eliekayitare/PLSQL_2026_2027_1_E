BEGIN
    DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
        host       => '&ollama_host',
        lower_port => &ollama_port,
        upper_port => &ollama_port,
        ace        => xs$ace_type(privilege_list => xs$name_list('http', 'connect'),
                                  principal_name => UPPER('&ai_user'),
                                  principal_type => xs_acl.ptype_db));
END;
/

PROMPT Network ACL: AI_READER_PY may call http://&ollama_host:&ollama_port
