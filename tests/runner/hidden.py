"""usage: hidden.py PROGRAM [arguments...]; runs a program on a desktop of its own and returns its exit code.

Its windows are real, but they are never shown and can not take the focus away from the programs that are in use.
The program ends together with this script. At the end, it is an error if one of its windows has been in front.
"""
import ctypes
import os
import subprocess
import sys
from ctypes import wintypes as w

user32 = ctypes.WinDLL("user32", use_last_error=True)
kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
DESKTOP = "PixelodgeTests"
GENERIC_ALL = 0x10000000
CREATE_SUSPENDED = 0x4
STARTF_USESTDHANDLES = 0x100
KILL_ON_JOB_CLOSE = 0x2000
EXTENDED_LIMITS = 9
PROCESS_LIST = 3
WAIT_TIMEOUT = 0x102


class StartupInfo(ctypes.Structure):
    _fields_ = [
        ("cb", w.DWORD), ("lpReserved", w.LPWSTR), ("lpDesktop", w.LPWSTR), ("lpTitle", w.LPWSTR),
        ("dwX", w.DWORD), ("dwY", w.DWORD), ("dwXSize", w.DWORD), ("dwYSize", w.DWORD),
        ("dwXCountChars", w.DWORD), ("dwYCountChars", w.DWORD), ("dwFillAttribute", w.DWORD), ("dwFlags", w.DWORD),
        ("wShowWindow", w.WORD), ("cbReserved2", w.WORD), ("lpReserved2", ctypes.c_void_p),
        ("hStdInput", w.HANDLE), ("hStdOutput", w.HANDLE), ("hStdError", w.HANDLE),
    ]


class ProcessInfo(ctypes.Structure):
    _fields_ = [("hProcess", w.HANDLE), ("hThread", w.HANDLE), ("dwProcessId", w.DWORD), ("dwThreadId", w.DWORD)]


class JobLimits(ctypes.Structure):
    _fields_ = [
        ("PerProcessUserTimeLimit", ctypes.c_int64), ("PerJobUserTimeLimit", ctypes.c_int64), ("LimitFlags", w.DWORD),
        ("MinimumWorkingSetSize", ctypes.c_size_t), ("MaximumWorkingSetSize", ctypes.c_size_t),
        ("ActiveProcessLimit", w.DWORD), ("Affinity", ctypes.c_size_t), ("PriorityClass", w.DWORD),
        ("SchedulingClass", w.DWORD), ("IoInfo", ctypes.c_uint64 * 6), ("ProcessMemoryLimit", ctypes.c_size_t),
        ("JobMemoryLimit", ctypes.c_size_t), ("PeakProcessMemoryUsed", ctypes.c_size_t),
        ("PeakJobMemoryUsed", ctypes.c_size_t),
    ]


class JobProcesses(ctypes.Structure):
    _fields_ = [("assigned", w.DWORD), ("count", w.DWORD), ("ids", ctypes.c_size_t * 64)]


user32.CreateDesktopW.restype = w.HANDLE
user32.CreateDesktopW.argtypes = [w.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
user32.GetForegroundWindow.restype = w.HWND
user32.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]
kernel32.CreateJobObjectW.restype = w.HANDLE
kernel32.CreateJobObjectW.argtypes = [ctypes.c_void_p, w.LPCWSTR]
kernel32.SetInformationJobObject.argtypes = [w.HANDLE, ctypes.c_int, ctypes.c_void_p, w.DWORD]
kernel32.QueryInformationJobObject.argtypes = [w.HANDLE, ctypes.c_int, ctypes.c_void_p, w.DWORD, ctypes.c_void_p]
kernel32.AssignProcessToJobObject.argtypes = [w.HANDLE, w.HANDLE]
kernel32.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
kernel32.ResumeThread.argtypes = [w.HANDLE]
kernel32.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
kernel32.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
kernel32.SetHandleInformation.argtypes = [w.HANDLE, w.DWORD, w.DWORD]
kernel32.GetStdHandle.restype = w.HANDLE
kernel32.CreateProcessW.argtypes = [
    w.LPCWSTR, w.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, w.BOOL, w.DWORD, ctypes.c_void_p, w.LPCWSTR,
    ctypes.POINTER(StartupInfo), ctypes.POINTER(ProcessInfo),
]


def check(result):
    if not result:
        raise ctypes.WinError(ctypes.get_last_error())
    return result


def is_in_front(job) -> bool:
    """Returns True if the window that is in use belongs to a program of the job."""
    process = w.DWORD()
    user32.GetWindowThreadProcessId(user32.GetForegroundWindow(), ctypes.byref(process))
    processes = JobProcesses()
    kernel32.QueryInformationJobObject(job, PROCESS_LIST, ctypes.byref(processes), ctypes.sizeof(processes), None)
    return process.value != 0 and process.value in processes.ids[: processes.count]


def main() -> int:
    os.environ["PIXELODGE_DISCORD"] = "off"  # The tests are not shown to other people on Discord.
    # The desktop exists for as long as a program uses it. Several launches can share it.
    check(user32.CreateDesktopW(DESKTOP, None, None, 0, GENERIC_ALL, None))
    job = check(kernel32.CreateJobObjectW(None, None))
    limits = JobLimits(LimitFlags=KILL_ON_JOB_CLOSE)
    check(kernel32.SetInformationJobObject(job, EXTENDED_LIMITS, ctypes.byref(limits), ctypes.sizeof(limits)))
    startup = StartupInfo(lpDesktop=DESKTOP, dwFlags=STARTF_USESTDHANDLES)
    startup.cb = ctypes.sizeof(startup)
    for field, number in [("hStdInput", -10), ("hStdOutput", -11), ("hStdError", -12)]:
        handle = kernel32.GetStdHandle(w.DWORD(number & 0xFFFFFFFF))
        kernel32.SetHandleInformation(handle, 1, 1)
        setattr(startup, field, handle)
    process = ProcessInfo()
    command = ctypes.create_unicode_buffer(subprocess.list2cmdline([os.path.abspath(sys.argv[1]), *sys.argv[2:]]))
    check(kernel32.CreateProcessW(
        None, command, None, None, True, CREATE_SUSPENDED, None, None, ctypes.byref(startup), ctypes.byref(process)
    ))
    if not kernel32.AssignProcessToJobObject(job, process.hProcess):
        error = ctypes.WinError(ctypes.get_last_error())
        kernel32.TerminateProcess(process.hProcess, 1)
        raise error
    kernel32.ResumeThread(process.hThread)
    was_in_front = False
    while kernel32.WaitForSingleObject(process.hProcess, 50) == WAIT_TIMEOUT:
        was_in_front = was_in_front or is_in_front(job)
    if was_in_front:
        print("FAIL a window of the tests was in front of the other programs", flush=True)
    code = w.DWORD()
    kernel32.GetExitCodeProcess(process.hProcess, ctypes.byref(code))
    return 1 if was_in_front else code.value


if __name__ == "__main__":
    sys.exit(main())
