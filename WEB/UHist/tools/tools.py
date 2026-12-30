from django.db import connection
import json
import os
import subprocess
import sys

# Folder of UHistLib.py and SignalEq.py (the interfaces use the same one)
UHIST_LIB_DIR = os.environ.get('UHIST_LIB_DIR', '/UHist/BIN/Lib')
# Calculated tag test program and the Python that runs it (needs pyodbc, UHistLib...)
UHIST_CALCTEST = os.environ.get('UHIST_CALCTEST', '/UHist/BIN/Main/CalcTest.py')
UHIST_PYTHON = os.environ.get('UHIST_PYTHON', 'python3')
CALCTEST_TIMEOUT = 20       # seconds


def evaluate_signal_equation(strSignal, strEquation):
    """Test of Tags.SignalToValueEq with the code used by the interfaces (SignalEq.py).

    Returns (True, value) or (False, error message). Never raises.
    """
    try:
        if UHIST_LIB_DIR not in sys.path:
            sys.path.append(UHIST_LIB_DIR)
        import SignalEq
    except ImportError:
        return False, 'SignalEq.py not found in ' + UHIST_LIB_DIR + ' (UHIST_LIB_DIR)'

    try:
        dblSignal = float((strSignal or '').replace(',', '.').strip())
    except ValueError:
        return False, 'the Typical value (Typique) is empty or not a number: it is the signal used by the test'
    try:
        return True, SignalEq.evaluate(dblSignal, strEquation)
    except SignalEq.EquationError as e:
        return False, str(e)


def run_calc_test(strEquation):
    """Test of a calculated tag equation: runs CalcTest.py, WITHOUT a shell.

    The equation is a single argument of the program, never a command line, so it
    cannot run another command (it replaces xp_cmdshell of sc_TestCalcWrapper).
    Returns (True, value) or (False, error message). Never raises.
    """
    if not os.path.isfile(UHIST_CALCTEST):
        return False, 'CalcTest.py not found: ' + UHIST_CALCTEST + ' (UHIST_CALCTEST)'
    try:
        result = subprocess.run([UHIST_PYTHON, UHIST_CALCTEST, strEquation],
                                capture_output=True, text=True, timeout=CALCTEST_TIMEOUT)
    except subprocess.TimeoutExpired:
        return False, 'CalcTest.py: no answer after ' + str(CALCTEST_TIMEOUT) + ' s'
    except OSError as e:
        return False, 'CalcTest.py cannot be started (' + UHIST_PYTHON + '): ' + str(e)

    lines = [s.strip() for s in result.stdout.splitlines() if s.strip()]
    if not lines:
        lastErr = [s.strip() for s in result.stderr.splitlines() if s.strip()]
        return False, lastErr[-1] if lastErr else 'CalcTest.py gave no result'
    strLast = lines[-1]
    if strLast.startswith('ERROR'):
        return False, strLast[5:].strip()
    try:
        return True, float(strLast)
    except ValueError:
        return False, strLast
