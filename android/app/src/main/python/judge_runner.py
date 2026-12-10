import contextlib
import io
import json
import re
import time
import typing


def _import(name, globals=None, locals=None, fromlist=(), level=0):
    if name != "typing":
        raise ImportError("Only the typing module is available")
    return typing


SAFE_BUILTINS = {
    "__build_class__": __build_class__,
    "__import__": _import,
    "abs": abs,
    "all": all,
    "any": any,
    "bool": bool,
    "dict": dict,
    "enumerate": enumerate,
    "Exception": Exception,
    "float": float,
    "int": int,
    "isinstance": isinstance,
    "len": len,
    "list": list,
    "max": max,
    "min": min,
    "object": object,
    "range": range,
    "set": set,
    "str": str,
    "sum": sum,
    "tuple": tuple,
    "TypeError": TypeError,
    "ValueError": ValueError,
    "zip": zip,
}


def _result_json(value):
    return json.dumps(value, separators=(",", ":"), sort_keys=True, allow_nan=False)


def _matches(slug, input_data, output, expected):
    if slug != "two-sum" or expected == []:
        return _result_json(output) == _result_json(expected)
    values, target = input_data["arguments"]
    return (
        isinstance(output, list)
        and len(output) == 2
        and all(type(index) is int for index in output)
        and 0 <= output[0] < output[1] < len(values)
        and values[output[0]] + values[output[1]] == target
    )


def run(payload_json):
    payload = json.loads(payload_json)
    mode = payload.get("mode", "tests")
    if (
        not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", payload.get("problemSlug", ""))
        or payload.get("language") != "python"
        or len(payload.get("sourceCode", "").encode()) > 65536
        or mode not in ("scratch", "tests", "submit")
    ):
        raise ValueError("Invalid judge request")
    tests = payload.get("tests", [])
    if mode != "scratch":
        if not isinstance(tests, list) or not 0 < len(tests) <= 100:
            raise ValueError("Select between 1 and 100 tests")
        for test in tests:
            if (
                not isinstance(test, dict)
                or not isinstance(test.get("id"), str)
                or not isinstance(test.get("input"), dict)
                or (mode == "submit" and "expected" not in test)
            ):
                raise ValueError("Invalid judge test case")

    captured_out, captured_err = io.StringIO(), io.StringIO()
    results = []
    started = time.perf_counter()
    try:
        builtins = (
            {**SAFE_BUILTINS, "print": print}
            if mode == "scratch"
            else SAFE_BUILTINS
        )
        namespace = {
            "__name__": "submission",
            "__builtins__": builtins,
        }
        with contextlib.redirect_stdout(captured_out), contextlib.redirect_stderr(
            captured_err
        ):
            exec(compile(payload["sourceCode"], "submission.py", "exec"), namespace)
            if mode != "scratch":
                solve = namespace.get("solve")
                if not callable(solve):
                    raise TypeError("Define a callable solve(data)")
                for test in tests:
                    answer = solve(json.loads(json.dumps(test["input"])))
                    output = _result_json(answer)
                    verified = "expected" in test
                    expected = _result_json(test["expected"]) if verified else ""
                    valid = not verified or _matches(
                        payload["problemSlug"], test["input"], answer, test["expected"]
                    )
                    results.append(
                        {
                            "id": test["id"],
                            "passed": valid,
                            "output": output,
                            "expected": expected,
                            "error": None if valid else "Wrong Answer",
                        }
                    )
        passed = sum(item["passed"] for item in results)
        status = "passed" if mode == "scratch" or passed == len(results) else "failed"
        error = captured_err.getvalue()
    except Exception as exception:
        passed, status = 0, "error"
        error = captured_err.getvalue() + type(exception).__name__ + ": " + str(exception)
    return json.dumps(
        {
            "status": status,
            "stdout": captured_out.getvalue()[:65536],
            "stderr": error[:65536],
            "executionTimeMs": int((time.perf_counter() - started) * 1000),
            "memoryUsageBytes": None,
            "passedTests": passed,
            "totalTests": len(tests),
            "testResults": results,
        },
        separators=(",", ":"),
    )
