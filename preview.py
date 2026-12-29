"""List available calls without importing the client or making network requests."""

import ast
import inspect
import json
from pathlib import Path


class Example:
    MODULE = "zoro"
    FUNCTIONS = ('scrape_product', 'scrape_search_listing')

    @classmethod
    def definitions(cls) -> dict:
        module = ast.parse(Path(__file__).with_name(cls.MODULE + ".py").read_text(encoding="utf-8"))
        return {
            node.name: node for node in module.body if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))
        }

    @staticmethod
    def signature(function: ast.FunctionDef | ast.AsyncFunctionDef) -> dict:
        args = function.args
        if args.posonlyargs or args.vararg:
            raise ValueError("This launcher requires named arguments")
        split = len(args.args) - len(args.defaults)
        required = [arg.arg for arg in args.args[:split]]
        optional = [arg.arg for arg in args.args[split:]]
        for arg, value in zip(args.kwonlyargs, args.kw_defaults):
            (required if value is None else optional).append(arg.arg)
        return {
            "async": isinstance(function, ast.AsyncFunctionDef),
            "required": required,
            "optional": optional,
            "extra_keywords": bool(args.kwarg),
        }

    @classmethod
    def describe(cls) -> dict:
        definitions = cls.definitions()
        return {name: cls.signature(definitions[name]) for name in cls.FUNCTIONS}

    @classmethod
    def validate(cls, name: str, inputs: dict) -> None:
        if not isinstance(inputs, dict):
            raise TypeError("Pass named arguments as a JSON object")
        fields = cls.describe()[name]
        parameters = cls.definitions()[name].args
        for arg in parameters.args + parameters.kwonlyargs:
            if arg.arg not in inputs:
                continue
            hint = ast.unparse(arg.annotation) if arg.annotation else ""
            for kind in (int, bool):
                if hint in (kind.__name__, f"Optional[{kind.__name__}]") and type(inputs[arg.arg]) is not kind:
                    raise TypeError(f"{arg.arg} requires a JSON {kind.__name__}")
            if (arg.arg in ("max_pages", "max_scrape_pages") and type(inputs[arg.arg]) is not int
                    or arg.arg == "scrape_all_pages" and type(inputs[arg.arg]) is not bool):
                raise TypeError(f"Check the JSON type for {arg.arg}")
        param = inspect.Parameter
        params = [param(key, param.KEYWORD_ONLY) for key in fields["required"]]
        params.extend(param(key, param.KEYWORD_ONLY, default=None) for key in fields["optional"])
        if fields["extra_keywords"]:
            params.append(param("kwargs", param.VAR_KEYWORD))
        inspect.Signature(params).bind(**inputs)


if __name__ == "__main__":
    print(json.dumps(Example.describe(), indent=2))
