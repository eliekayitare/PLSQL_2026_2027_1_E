"""Read FindBack settings from process environment or Windows Credential Manager."""

import os


SERVICE_NAME = "FindBack Rwanda"


def get_setting(name, default=None):
    """Prefer a process override, then use the current Windows user's vault."""
    value = os.environ.get(name)
    if value:
        return value

    if os.name != "nt":
        return default

    try:
        import keyring
        from keyring.backends.Windows import WinVaultKeyring

        backend = keyring.get_keyring()
        if not isinstance(backend, WinVaultKeyring):
            return default
        return keyring.get_password(SERVICE_NAME, name) or default
    except Exception:
        return default

