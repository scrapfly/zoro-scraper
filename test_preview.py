import ast
import asyncio
import unittest
import json
import runpy
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock, patch

from preview import Example
from run import Scraper


class TestExample(unittest.IsolatedAsyncioTestCase):
    def test_contract(self):
        self.assertEqual(Example.describe(), {'scrape_product': {'async': True,
                    'extra_keywords': False,
                    'optional': [],
                    'required': ['urls']},
 'scrape_search_listing': {'async': True,
                           'extra_keywords': False,
                           'optional': ['max_pages',
                                        'scrape_all_pages',
                                        'sort_by',
                                        'sort_order',
                                        'filters'],
                           'required': ['query']}})

    def test_async_contract(self):
        regular = ast.parse("def fetch(url): pass").body[0]
        coroutine = ast.parse("async def fetch(url): pass").body[0]
        self.assertNotEqual(Example.signature(regular), Example.signature(coroutine))

    @staticmethod
    def synchronous_call(**inputs):
        try:
            asyncio.get_running_loop()
        except RuntimeError:
            return []
        raise AssertionError("Synchronous code needs a separate thread")

    def test_json_output(self):
        def report(**inputs):
            print("diagnostic")
            return [{"count": 1}]

        name = Example.FUNCTIONS[0]
        fields = Example.describe()[name]
        method = AsyncMock(side_effect=report) if fields["async"] else report
        module = SimpleNamespace(BASE_CONFIG={}, **{name: method})
        output, errors = StringIO(), StringIO()
        with patch.dict("sys.modules", {Example.MODULE: module}), patch.dict("os.environ", SCRAPFLY_KEY="sample"):
            with patch("sys.argv", ["run.py", name, "{}"]), patch.object(Example, "validate"):
                with redirect_stdout(output), redirect_stderr(errors):
                    runpy.run_path("run.py", run_name="__main__")
        self.assertEqual(json.loads(output.getvalue()), [{"count": 1}])
        self.assertIn("diagnostic", errors.getvalue())

    async def test_dispatch(self):
        for name, fields in Example.describe().items():
            with self.subTest(name=name):
                method = AsyncMock(return_value=[]) if fields["async"] else Mock(side_effect=self.synchronous_call)
                module = SimpleNamespace(BASE_CONFIG={}, **{name: method})
                inputs = dict.fromkeys(fields["required"], "sample")
                arguments = Example.definitions()[name].args
                for arg in arguments.args + arguments.kwonlyargs:
                    hint = ast.unparse(arg.annotation) if arg.annotation else ""
                    if hint in ("int", "Optional[int]") or arg.arg in ("max_pages", "max_scrape_pages"):
                        inputs[arg.arg] = 1
                    if hint in ("bool", "Optional[bool]") or arg.arg == "scrape_all_pages":
                        inputs[arg.arg] = False
                Example.validate(name, inputs)
                for key, value in inputs.items():
                    if type(value) in (bool, int):
                        with self.assertRaises(TypeError):
                            Example.validate(name, {**inputs, key: str(value)})
                if fields["required"]:
                    with self.assertRaises(TypeError):
                        Example.validate(name, {})
                if not fields["extra_keywords"]:
                    with self.assertRaises(TypeError):
                        Example.validate(name, {**inputs, "unknown_input": 1})
                with patch.dict("sys.modules", {Example.MODULE: module}):
                    self.assertEqual(await Scraper.run(name, inputs), [])
                method.assert_called_once_with(**inputs)
