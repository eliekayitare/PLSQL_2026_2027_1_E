"""Start and stop the local dashboard using a Windows job for owned processes."""

import argparse
import ast
from contextlib import contextmanager
import ctypes
from ctypes import wintypes
from getpass import getpass
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import sys
import time
from urllib.request import ProxyHandler, build_opener
from uuid import uuid4

LAUNCHER = Path(__file__).resolve().parents[1]
ROOT = LAUNCHER.parent
RUNTIME = LAUNCHER / ".launcher"
STATE = RUNTIME / "job.txt"
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
HTTP = build_opener(ProxyHandler({}))


class LaunchError(Exception):
    pass


def app_settings():
    app_tree = ast.parse((ROOT / "web/app.py").read_text(encoding="utf-8"))
    run = next(node for node in ast.walk(app_tree)
               if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute)
               and isinstance(node.func.value, ast.Name) and node.func.value.id == "app"
               and node.func.attr == "run")
    values = {arg.arg: ast.literal_eval(arg.value) for arg in run.keywords
              if arg.arg in {"host", "port"}}
    ai_tree = ast.parse((ROOT / "web/ask_data.py").read_text(encoding="utf-8"))
    model = next(ast.literal_eval(node.value) for node in ai_tree.body
                 if isinstance(node, ast.Assign)
                 and any(isinstance(name, ast.Name) and name.id == "MODEL" for name in node.targets))
    return values["host"], values["port"], model


def powershell(*args, cwd=ROOT):
    return subprocess.run(
        ["powershell.exe", "-NoProfile", "-NonInteractive", *args],
        cwd=cwd, capture_output=True, text=True, errors="replace",
        creationflags=NO_WINDOW, timeout=50,
    )


def flask_command():
    # Run the same interpreter directly so Windows Store aliases cannot spawn
    # it outside the job. Preserve the venv path normally set by its redirector.
    get_module_path = ctypes.WinDLL("kernel32", use_last_error=True).GetModuleFileNameW
    get_module_path.argtypes = [wintypes.HMODULE, wintypes.LPWSTR, wintypes.DWORD]
    get_module_path.restype = wintypes.DWORD
    path = ctypes.create_unicode_buffer(32768)
    size = get_module_path(None, path, len(path))
    if not size or size == len(path):
        raise ctypes.WinError(ctypes.get_last_error())
    return [path.value, "-m", "web.app"], dict(os.environ, __PYVENV_LAUNCHER__=sys.executable)


def tcp_ready(host, port):
    try:
        with socket.create_connection((host, port), timeout=1):
            return True
    except OSError:
        return False


def read_http(url):
    try:
        with HTTP.open(url, timeout=3) as response:
            return response.read()
    except OSError:
        return b""


def wait_ready(check, timeout, message, process=None):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if process is not None and process.poll() is not None:
            raise LaunchError(message + " The process exited. Check the log in .launcher.")
        result = check()
        if result:
            return result
        time.sleep(1)
    raise LaunchError(message)


def oracle_ready(verify_login):
    try:
        import oracledb
        import flask  # Verify both project dependencies before starting services.
    except ImportError:
        raise LaunchError("Flask or oracledb is missing. Follow the README's environment setup.") from None

    dsn = os.environ.get("SOCIAL_ORACLE_DSN", "localhost:1521/XEPDB1")
    params = oracledb.ConnectParams()
    try:
        params.parse_connect_string(dsn)
    except (oracledb.Error, ValueError):
        raise LaunchError("Oracle connection address could not be resolved. Check SOCIAL_ORACLE_DSN.") from None
    host, port, service = params.host, params.port, params.service_name
    if not isinstance(host, str) or not isinstance(port, int):
        if not verify_login:
            raise LaunchError("Use START_APP.bat --verify-login to check this Oracle connection configuration.")
    elif host.lower() in {"localhost", "127.0.0.1", "::1"}:
        print("Checking local Oracle XE services...", flush=True)
        check = powershell("-Command", r"""
$ErrorActionPreference = 'Stop'
$db = Get-Service -Name 'OracleServiceXE' -ErrorAction SilentlyContinue
$listeners = @(Get-Service -Name 'Oracle*Listener*' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'XE' })
if ($listeners.Count -eq 0) {
    $all = @(Get-Service -Name 'Oracle*Listener*' -ErrorAction SilentlyContinue)
    if ($all.Count -eq 1) { $listeners = $all }
}
foreach ($service in (@($db) + $listeners)) {
    if ($service -and $service.Status -eq 'Stopped') {
        try { Start-Service -InputObject $service -ErrorAction Stop }
        catch { [Console]::Error.WriteLine("Could not start " + $service.Name) }
    }
}
foreach ($entry in (@($db) + $listeners)) {
    if (-not $entry) { continue }
    $serviceKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $entry.Name
    $image = (Get-ItemProperty -LiteralPath $serviceKey -Name ImagePath).ImagePath
    if ($image -match '^\s*"?(.+?\.exe)(?:"|\s|$)') {
        $exe = Join-Path (Split-Path $Matches[1]) 'lsnrctl.exe'
        if (Test-Path -LiteralPath $exe) { $exe }
    }
}
""")
        if check.stderr.strip():
            print("Oracle service discovery or start was limited. If Oracle is stopped, start XE "
                  "and its listener once in Windows Services with an authorized account.", flush=True)
        control = shutil.which("lsnrctl") or next(
            (line.strip() for line in check.stdout.splitlines() if Path(line.strip()).is_file()), None
        )

        def service_registered():
            if not tcp_ready(host, port):
                return False
            if verify_login:
                return True
            if not control or not service:
                return False
            try:
                listener_host = "127.0.0.1" if host.lower() == "localhost" else host
                address = f"(ADDRESS=(PROTOCOL=TCP)(HOST={listener_host})(PORT={port}))"
                result = subprocess.run([control, "services", address], capture_output=True, text=True,
                                        errors="replace", creationflags=NO_WINDOW, timeout=8)
            except (OSError, subprocess.TimeoutExpired):
                return False
            services = re.split(r'(?im)^\s*Service\s+"([^"]+)"', result.stdout)
            return any(services[i].lower() == service.lower()
                       and re.search(r"\bstatus\s+READY\b", services[i + 1], re.I)
                       for i in range(1, len(services) - 1, 2))

        if (not control or not service) and not verify_login:
            raise LaunchError("Oracle listener discovery failed. Start XE and its listener if needed, "
                              "then run START_APP.bat --verify-login for a direct connection check.")
        wait_ready(service_registered, 120, "Oracle did not report the requested database service ready. "
                   "Check the XE listener and that XEPDB1 is open.")
        if not verify_login:
            print(f"Oracle listener reports {service} READY.", flush=True)
    else:
        if not verify_login:
            raise LaunchError("For a remote Oracle address, run START_APP.bat --verify-login "
                              "to confirm the configured database is accessible.")
        wait_ready(lambda: tcp_ready(host, port), 60, "The configured Oracle address did not respond.")

    if verify_login:
        username = input("Oracle project username: ").strip()
        password = getpass("Oracle password (hidden): ")
        try:
            with oracledb.connect(user=username, password=password, dsn=dsn,
                                 tcp_connect_timeout=5, retry_count=0) as conn:
                conn.call_timeout = 8000
                with conn.cursor() as cursor:
                    role = cursor.callfunc("SOCIAL_28036.REPORT_PKG.CURRENT_ROLE", str)
            print(f"Authenticated Oracle project check passed ({role}).", flush=True)
        except oracledb.Error as exc:
            error = getattr(exc.args[0], "full_code", "Oracle error")
            raise LaunchError(f"Oracle project connection failed ({error}). Verify the account and service.") from None


class Worker:
    def __init__(self, handle, api):
        self.handle = handle
        self.api = api

    def poll(self):
        if self.api.WaitForSingleObject(self.handle, 0) == self.api.WAIT_OBJECT_0:
            return self.api.GetExitCodeProcess(self.handle)
        return None

    def close(self):
        self.api.CloseHandle(self.handle)


class Job:
    """Only processes assigned to this named Windows Job Object can be stopped."""

    def __init__(self, kernel, handle):
        self.kernel = kernel
        self.handle = handle

    @classmethod
    def open(cls, name, create=False):
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        specs = {
            "CreateJobObjectW": ([wintypes.LPVOID, wintypes.LPCWSTR], wintypes.HANDLE),
            "OpenJobObjectW": ([wintypes.DWORD, wintypes.BOOL, wintypes.LPCWSTR], wintypes.HANDLE),
            "AssignProcessToJobObject": ([wintypes.HANDLE, wintypes.HANDLE], wintypes.BOOL),
            "TerminateJobObject": ([wintypes.HANDLE, wintypes.UINT], wintypes.BOOL),
            "QueryInformationJobObject": ([wintypes.HANDLE, ctypes.c_int, wintypes.LPVOID,
                                           wintypes.DWORD, wintypes.LPVOID], wintypes.BOOL),
            "ResumeThread": ([wintypes.HANDLE], wintypes.DWORD),
            "CloseHandle": ([wintypes.HANDLE], wintypes.BOOL),
        }
        for api, (argtypes, restype) in specs.items():
            function = getattr(kernel, api)
            function.argtypes, function.restype = argtypes, restype
        handle = (kernel.CreateJobObjectW(None, name) if create
                  else kernel.OpenJobObjectW(0x0001 | 0x0004 | 0x0008, False, name))
        if not handle:
            if not create and ctypes.get_last_error() == 2:
                return None
            raise ctypes.WinError(ctypes.get_last_error())
        return cls(kernel, handle)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.kernel.CloseHandle(self.handle)

    def active(self):
        # JOBOBJECT_BASIC_ACCOUNTING_INFORMATION: four time counters and four DWORDs.
        counters = (ctypes.c_uint32 * 12)()
        if not self.kernel.QueryInformationJobObject(self.handle, 1, counters, ctypes.sizeof(counters), None):
            raise ctypes.WinError(ctypes.get_last_error())
        return counters[10]

    def contains(self, pid):
        capacity = max(self.active(), 1)
        while True:
            class ProcessList(ctypes.Structure):
                _fields_ = [
                    ("assigned", wintypes.DWORD),
                    ("count", wintypes.DWORD),
                    ("ids", ctypes.c_size_t * capacity),
                ]

            processes = ProcessList()
            if self.kernel.QueryInformationJobObject(
                self.handle, 3, ctypes.byref(processes), ctypes.sizeof(processes), None
            ):
                return pid in processes.ids[:processes.count]
            error = ctypes.get_last_error()
            if error != 234:  # ERROR_MORE_DATA
                raise ctypes.WinError(error)
            capacity = max(capacity * 2, processes.assigned)

    def spawn(self, args, log_name, env=None):
        import _winapi
        import msvcrt

        # Attach the suspended process before Python's venv redirector or
        # Ollama can spawn descendants. Those descendants inherit the job.
        with (RUNTIME / log_name).open("wb") as log, open(os.devnull, "rb") as null:
            output = msvcrt.get_osfhandle(log.fileno())
            source = msvcrt.get_osfhandle(null.fileno())
            # Keep the named job open after the launcher exits so the next
            # invocation can reopen it. Workers release their handles on exit.
            inherited = [source, output, self.handle]
            startup = subprocess.STARTUPINFO(
                dwFlags=subprocess.STARTF_USESTDHANDLES, hStdInput=source,
                hStdOutput=output, hStdError=output,
                lpAttributeList={"handle_list": inherited},
            )
            try:
                for resource in inherited:
                    os.set_handle_inheritable(resource, True)
                handle, thread, _, _ = _winapi.CreateProcess(
                    args[0], subprocess.list2cmdline(args), None, None, True,
                    NO_WINDOW | 0x00000004, env, str(ROOT), startup,
                )
            finally:
                for resource in inherited:
                    os.set_handle_inheritable(resource, False)
        try:
            if not self.kernel.AssignProcessToJobObject(self.handle, handle):
                raise ctypes.WinError(ctypes.get_last_error())
            if self.kernel.ResumeThread(thread) == 0xFFFFFFFF:
                raise ctypes.WinError(ctypes.get_last_error())
        except BaseException:
            try:
                _winapi.TerminateProcess(handle, 1)
            finally:
                _winapi.CloseHandle(handle)
            raise
        finally:
            _winapi.CloseHandle(thread)
        return Worker(handle, _winapi)

    def stop(self):
        if self.active() and not self.kernel.TerminateJobObject(self.handle, 0):
            raise ctypes.WinError(ctypes.get_last_error())
        wait_ready(lambda: self.active() == 0, 15, "Application shutdown is still in progress.")


@contextmanager
def locked():
    import msvcrt

    RUNTIME.mkdir(exist_ok=True)
    with (RUNTIME / "launcher.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError:
            raise LaunchError("Another launcher operation is running. Wait for it to finish.") from None
        try:
            yield
        finally:
            lock.seek(0)
            msvcrt.locking(lock.fileno(), msvcrt.LK_UNLCK, 1)


def previous_job():
    if not STATE.exists():
        return None
    name = STATE.read_text(encoding="ascii").strip()
    if re.fullmatch(r"Local\\SocialEngagement-[a-f0-9]{32}", name):
        return Job.open(name)
    raise LaunchError("The launcher state is invalid. Check .launcher/job.txt before removing it.")


def owned_port(job, host, port):
    result = subprocess.run(["netstat.exe", "-ano", "-p", "tcp"], capture_output=True,
                            text=True, errors="replace", creationflags=NO_WINDOW, timeout=5)
    for line in result.stdout.splitlines():
        fields = line.split()
        if (len(fields) == 5 and fields[1] == f"{host}:{port}"
                and fields[2] == "0.0.0.0:0" and fields[4].isdigit()
                and job.contains(int(fields[4]))):
            return True
    return False


def ollama_models():
    data = read_http("http://127.0.0.1:11434/api/tags")
    try:
        models = json.loads(data)["models"]
        return {item["name"] for item in models}
    except (ValueError, KeyError, TypeError):
        return None


def ollama_available():
    models = ollama_models()
    return (models,) if models is not None else None


def ai_ready(job, model):
    print(f"Checking Ollama model {model}...", flush=True)
    models = ollama_models()
    if models is None:
        if tcp_ready("127.0.0.1", 11434):
            models = wait_ready(ollama_available,
                                30, "Port 11434 is occupied and did not respond as Ollama.")[0]
        else:
            local = Path(os.environ["LOCALAPPDATA"]) / "Programs" / "Ollama" / "ollama.exe"
            exe = shutil.which("ollama") or (str(local) if local.is_file() else None)
            if not exe:
                raise LaunchError("Ollama was not found. Install or open the existing Ollama Windows app.")
            process = job.spawn([exe, "serve"], "ollama.log",
                                dict(os.environ, OLLAMA_HOST="127.0.0.1:11434"))
            try:
                models = wait_ready(ollama_available, 90, "Ollama did not become ready.", process)[0]
            finally:
                process.close()
    if model not in models:
        raise LaunchError(f"Ollama is running but {model} is missing. Start Ollama and run: ollama pull {model}")


def show_app(url):
    try:
        script = (LAUNCHER / "launcher/shortcut.ps1").read_text(encoding="utf-8")
        result = powershell("-Command", script, cwd=LAUNCHER)
        if result.returncode:
            print("Desktop shortcut could not be created. You can still double-click START_APP.bat.")
        else:
            print("Desktop shortcut ready: Social Engagement.")
    except (OSError, subprocess.TimeoutExpired):
        print("Desktop shortcut could not be created. You can still double-click START_APP.bat.")
    try:
        os.startfile(url)
    except OSError:
        raise LaunchError(f"The application is running. Open {url} in your browser.") from None


def start(verify_login):
    host, port, model = app_settings()
    url = f"http://{host}:{port}/login"
    old = previous_job()
    if old:
        with old:
            if owned_port(old, host, port) and b"Social Engagement" in read_http(url):
                oracle_ready(verify_login)
                ai_ready(old, model)
                print("Social Engagement is already running.", flush=True)
                show_app(url)
                return
            if old.active():
                print("Cleaning up the previous launcher session.", flush=True)
                old.stop()
    STATE.unlink(missing_ok=True)
    if tcp_ready(host, port):
        raise LaunchError(f"Port {port} is already in use. Close the other server yourself and retry.")
    oracle_ready(verify_login)
    name = "Local\\SocialEngagement-" + uuid4().hex
    with Job.open(name, create=True) as job:
        STATE.write_text(name, encoding="ascii")
        try:
            ai_ready(job, model)
            print("Starting Flask dashboard...", flush=True)
            args, env = flask_command()
            process = job.spawn(args, "flask.log", env)
            try:
                wait_ready(lambda: b"Social Engagement" in read_http(url) and owned_port(job, host, port),
                           60, "Dashboard did not become ready on its configured port.", process)
            finally:
                process.close()
        except BaseException:
            job.stop()
            STATE.unlink(missing_ok=True)
            raise
    print(f"Dashboard ready at {url}", flush=True)
    show_app(url)


def stop():
    job = previous_job()
    if job:
        with job:
            job.stop()
        print("Social Engagement stopped. Shared services were left alone.")
    else:
        print("No launcher-managed Social Engagement processes are running.")
    STATE.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["start", "stop"])
    parser.add_argument("--verify-login", action="store_true")
    args = parser.parse_args()
    if os.name != "nt":
        parser.exit(1, "Run this launcher on Windows.\n")
    try:
        with locked():
            if args.action == "start":
                start(args.verify_login)
            else:
                stop()
    except LaunchError as exc:
        parser.exit(1, f"\n{exc}\n")
    except (OSError, subprocess.SubprocessError) as exc:
        code = getattr(exc, "winerror", None) or getattr(exc, "errno", None)
        parser.exit(1, f"\nLauncher operation failed ({type(exc).__name__}, code {code}). "
                    "See the startup messages and README.\n")


if __name__ == "__main__":
    main()
