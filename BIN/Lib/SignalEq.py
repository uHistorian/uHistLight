#################################################################################
#
#   uHistorian (c) 2020-2026 - PolyForm Shield License 1.0.0, see LICENSE (27DEC2026)
#   Signal -> Value equation (Tags.SignalToValueEq)
#
#   Title:      SignalEq.py
#   By:         M.Daigle
#   Date:       Dec 17, 2026
#
#   Evaluates the equation that turns the signal read on a device into the value
#   stored in the tag. No dependency (no database, no Django), so that the same code
#   runs in:
#       - UHistLib.convertSignalToValue()  (MQTT and OpenWeather interfaces)
#       - the Test button of the Signal tab of the Tags page (Django, tools/tools.py)
#   Keep ONE copy of this file, in the Lib folder (/UHist/BIN/Lib).
#
#   The equation uses the variable SignalVal (or SignalValue) for the signal.
#   Examples:
#       4-20 mA to a pressure of 0-10 bar:   (SignalVal - 4) / 16 * 10
#       Fahrenheit to Celsius:               (SignalVal - 32) / 1.8
#   Available: the functions and constants of the math module (sqrt, log, pi...), abs, min,
#   max, round, pow, + - * / // % **, comparisons, 'and', 'or', 'not' and 'a if cond else b'.
#   Anything else (attribute, import, subscript, lambda, text...) is refused.
#
#   Modified by     Date        Comments
#   M.Daigle        17DEC2026   First version (moved from UHistLib.py)
#
##################################################################################

import ast
import math

SIGNAL_VAR_NAMES = ("SignalVal", "SignalValue")

_FUNCTIONS = {k: getattr(math, k) for k in dir(math)
              if not k.startswith('_') and callable(getattr(math, k))}
_FUNCTIONS.update({'abs': abs, 'min': min, 'max': max, 'round': round, 'pow': pow})
_CONSTANTS = {k: getattr(math, k) for k in ('pi', 'e', 'tau')}
_ALLOWED_NODES = (ast.Expression, ast.BinOp, ast.UnaryOp, ast.BoolOp, ast.Compare, ast.IfExp,
                  ast.Call, ast.Name, ast.Load, ast.Constant,
                  ast.operator, ast.unaryop, ast.boolop, ast.cmpop)
_CACHE = {}          # equation text -> compiled code (the same equation runs at every reading)


class EquationError(ValueError):
    pass


def _compileEquation(strEquation):
    # compile an equation once; raise EquationError if it uses something that is not allowed
    code = _CACHE.get(strEquation)
    if code is not None:
        return code
    try:
        tree = ast.parse(strEquation.strip(), mode='eval')
    except SyntaxError as e:
        raise EquationError("syntax error: " + str(e.msg))
    except ValueError as e:
        raise EquationError(str(e))
    for node in ast.walk(tree):
        if not isinstance(node, _ALLOWED_NODES):
            raise EquationError("'" + type(node).__name__ + "' is not allowed")
        if isinstance(node, ast.Constant) and not isinstance(node.value, (int, float, bool)):
            raise EquationError("only numbers are allowed as constants")
        if isinstance(node, ast.Call):
            if not isinstance(node.func, ast.Name) or node.func.id not in _FUNCTIONS or node.keywords:
                raise EquationError("unknown function in the equation")
        if isinstance(node, ast.Name) and node.id not in SIGNAL_VAR_NAMES \
                and node.id not in _FUNCTIONS and node.id not in _CONSTANTS:
            raise EquationError("unknown name '" + node.id + "'")
    code = compile(tree, '<SignalToValueEq>', 'eval')
    if len(_CACHE) < 500:
        _CACHE[strEquation] = code
    return code


def evaluate(dblSignal, strEquation):
    # Returns the value (float) computed from the signal.
    #   no equation (None or empty): the signal itself is the value
    #   raises EquationError if the equation is refused, fails (division by zero, math
    #   domain error...) or does not give a finite number
    if strEquation is None or str(strEquation).strip() == "":
        return dblSignal
    code = _compileEquation(str(strEquation))
    dictNames = {"__builtins__": {}}
    dictNames.update(_FUNCTIONS)
    dictNames.update(_CONSTANTS)
    for strVar in SIGNAL_VAR_NAMES:
        dictNames[strVar] = dblSignal
    try:
        dblValue = eval(code, dictNames)
    except Exception as e:
        raise EquationError(type(e).__name__ + ": " + str(e))
    if isinstance(dblValue, bool) or not isinstance(dblValue, (int, float)) or not math.isfinite(dblValue):
        raise EquationError("the result is not a finite number: " + repr(dblValue))
    return float(dblValue)

# END OF FILE
